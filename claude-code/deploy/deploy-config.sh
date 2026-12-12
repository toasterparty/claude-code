#!/usr/bin/env bash
# Deploys an unpacked claude-code/ payload into a Claude home and stamps the commit it came from.
# Sessions keep running from that home while it deploys, so every entry swaps in by rename and never
# sits half-copied, and a lock keeps two deploys from interleaving.
#
# Every change here is mirrored in deploy-config.ps1, and test/run-deploy-config-tests.* must pass on both.
set -euo pipefail
shopt -s nullglob

LOCK_NAME='.deploy.lock'
STAMP_NAME='.deployed-commit'
SETTINGS_NAME='settings.json'
# Matches the command of the statusLine entry that earlier deploys registered.
RETIRED_STATUS_LINE_PATTERN='hooks[/\\]status-line\.(sh|ps1)'
LOCK_WAIT_S=10
# A deploy takes well under a second, so a lock this old belongs to a deploy that was killed.
STALE_LOCK_MIN=2

source_dir=''
commit=''
claude_dir=''
lock_path=''
work_dir=''

fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }

require_commands() {
    for cmd in "$@"; do
        command -v "$cmd" >/dev/null 2>&1 || fail "'$cmd' not found"
    done
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --source) source_dir="${2:-}"; shift 2 ;;
            --commit) commit="${2:-}"; shift 2 ;;
            --claude-dir) claude_dir="${2:-}"; shift 2 ;;
            *) fail "unknown argument '$1'" ;;
        esac
    done
    [[ -d $source_dir ]] || fail "--source '$source_dir' is not a directory"
    [[ $commit =~ ^[0-9a-f]{40}$ ]] || fail "--commit '$commit' is not a full commit hash"
    [[ -n $claude_dir ]] || fail '--claude-dir is required'
}

take_lock() {
    local waited_s=0
    # noclobber makes the redirect an exclusive create, so only one deploy wins the lock.
    until (set -o noclobber; : > "$claude_dir/$LOCK_NAME") 2>/dev/null; do
        if [[ -n $(find "$claude_dir/$LOCK_NAME" -maxdepth 0 -mmin "+$STALE_LOCK_MIN" 2>/dev/null) ]]; then
            rm -f "$claude_dir/$LOCK_NAME"
            continue
        fi
        (( waited_s < LOCK_WAIT_S )) || fail "$claude_dir/$LOCK_NAME held by another deploy for ${LOCK_WAIT_S}s"
        sleep 1
        waited_s=$((waited_s + 1))
    done
    lock_path="$claude_dir/$LOCK_NAME"
}

cleanup() {
    [[ -n $work_dir ]] && rm -rf "$work_dir"
    [[ -n $lock_path ]] && rm -f "$lock_path"
    return 0
}

# Copies every payload entry but settings.json into a work directory inside the Claude home, where a
# rename into place stays on one filesystem and so cannot degrade into a copy.
stage_payload() {
    local entry
    work_dir="$(mktemp -d "$claude_dir/.deploy-XXXXXX")"
    mkdir "$work_dir/new" "$work_dir/old"
    for entry in "$source_dir"/* "$source_dir"/.[!.]*; do
        [[ $(basename "$entry") == "$SETTINGS_NAME" ]] && continue
        cp -R "$entry" "$work_dir/new/"
    done
}

# Replaces each Claude home entry the payload owns, moving the old one aside first and back on failure.
swap_entries() {
    local staged name dest
    for staged in "$work_dir/new"/* "$work_dir/new"/.[!.]*; do
        name="$(basename "$staged")"
        dest="$claude_dir/$name"
        if [[ -e $dest || -L $dest ]]; then
            mv "$dest" "$work_dir/old/$name"
        fi
        if ! mv "$staged" "$dest"; then
            [[ -e $work_dir/old/$name ]] && mv "$work_dir/old/$name" "$dest"
            fail "could not move $name into $claude_dir"
        fi
    done
}

# Hook commands need an absolute path, which only exists once the Claude home is known,
# so the tracked settings.json carries a placeholder instead, which arguments may follow. The
# agent-dashboard hook names the binary where the dashboard's install-and-add line puts it
# (~/.local/bin), the same for every Claude home of the user.
resolve_hook_placeholders() {
    jq --arg permission_gate "bash \"$claude_dir/hooks/permission-gate.sh\"" \
        --arg guidance_gate "bash \"$claude_dir/hooks/guidance-gate.sh\"" \
        --arg session_start "bash \"$claude_dir/hooks/session-start.sh\"" \
        --arg agenda_reminder "bash \"$claude_dir/hooks/agenda-reminder.sh\"" \
        --arg session_reserve "bash \"$claude_dir/hooks/session-reserve.sh\"" \
        --arg session_reserve_poll "bash \"$claude_dir/hooks/session-reserve-poll.sh\"" \
        --arg agent_dashboard_hook "\"$HOME/.local/bin/agent-dashboard\" hook" \
        '{
            "{{PERMISSION_GATE}}": $permission_gate,
            "{{GUIDANCE_GATE}}": $guidance_gate,
            "{{SESSION_START}}": $session_start,
            "{{AGENDA_REMINDER}}": $agenda_reminder,
            "{{SESSION_RESERVE}}": $session_reserve,
            "{{SESSION_RESERVE_POLL}}": $session_reserve_poll,
            "{{AGENT_DASHBOARD_HOOK}}": $agent_dashboard_hook
        } as $commands
        | walk(if type == "string" then reduce ($commands | to_entries[]) as $hook (.; split($hook.key) | join($hook.value)) else . end)' "$1"
}

# Enforces the tracked settings.json keys onto the Claude home's settings.json, keeping every key the
# user set that the tracked file leaves out, except a statusLine that still runs the status-line hook
# an earlier deploy registered and this one no longer ships.
merge_settings() {
    local tracked="$source_dir/$SETTINGS_NAME" target="$claude_dir/$SETTINGS_NAME"
    [[ -f $tracked ]] || return 0
    local current='{}' resolved="$work_dir/settings.resolved.json" merged="$work_dir/settings.merged.json"
    [[ -f $target ]] && current="$(cat "$target")"
    resolve_hook_placeholders "$tracked" > "$resolved"
    # On stdin, since a native Windows jq cannot open a process substitution.
    if ! printf '%s' "$current" | jq -s --arg retired_hook "$RETIRED_STATUS_LINE_PATTERN" \
        '.[0] |= (if (.statusLine.command? // "" | tostring | test($retired_hook)) then del(.statusLine) else . end) | .[0] * .[1]' \
        - "$resolved" > "$merged"; then
        printf 'Warning: %s is not valid JSON, left untouched\n' "$target" >&2
        return 0
    fi
    mv "$merged" "$target"
}

stamp_commit() {
    printf '%s\n' "$commit" > "$work_dir/stamp"
    mv "$work_dir/stamp" "$claude_dir/$STAMP_NAME"
}

main() {
    require_commands jq
    parse_args "$@"
    mkdir -p "$claude_dir"
    trap cleanup EXIT
    take_lock
    stage_payload
    swap_entries
    merge_settings
    stamp_commit
}

main "$@"
