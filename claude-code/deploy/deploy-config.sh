#!/usr/bin/env bash
# Deploys an unpacked claude-code/ payload into a Claude home and stamps the commit it came from.
# Sessions keep running from that home while it deploys, so every entry swaps in by rename and never
# sits half-copied, and a lock keeps two deploys from interleaving.
#
# Every change here is mirrored in deploy-config.ps1, and test/run-deploy-config-tests.* must pass on both.
set -euo pipefail
shopt -s nullglob dotglob

LOCK_NAME='.deploy.lock'
WORK_DIR_NAME='.deploy-work'
STAMP_NAME='.deployed-commit'
SETTINGS_NAME='settings.json'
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

# Hook commands need an absolute path, since a hook runs in its session's directory.
ensure_claude_dir() {
    mkdir -p "$claude_dir"
    claude_dir="$(cd -- "$claude_dir" && pwd)"
    [[ -w $claude_dir ]] || fail "$claude_dir is not writable"
}

# noclobber makes the redirect an exclusive create, so only one deploy wins the file.
try_create() {
    (set -o noclobber; : > "$1") 2>/dev/null
}

# Removes the lock a killed deploy left, and fails where there is none. Only the deploy that creates
# the guard may check and remove, or a slower one would remove the lock a faster one has since taken.
try_remove_stale_lock() {
    local lock="$1" guard="$1.takeover" status=1
    try_create "$guard" || return "$status"
    if [[ -n $(find "$lock" -maxdepth 0 -mmin "+$STALE_LOCK_MIN" 2>/dev/null) ]]; then
        rm -f "$lock" && status=0
    fi
    rm -f "$guard"
    return "$status"
}

take_lock() {
    local waited_s=0 lock="$claude_dir/$LOCK_NAME"
    until try_create "$lock"; do
        try_remove_stale_lock "$lock" && continue
        (( waited_s < LOCK_WAIT_S )) || fail "$lock held by another deploy for ${LOCK_WAIT_S}s"
        sleep 1
        waited_s=$((waited_s + 1))
    done
    lock_path="$lock"
}

cleanup() {
    if [[ -n $work_dir ]]; then
        restore_entries
        rm -rf "$work_dir"
    fi
    [[ -z $lock_path ]] || rm -f "$lock_path"
}

# Copies every payload entry but settings.json into a work directory inside the Claude home, where a
# rename into place stays on one filesystem and so cannot degrade into a copy. The lock makes the
# directory this deploy's alone, so one already there is left from a killed deploy.
stage_payload() {
    local entry
    work_dir="$claude_dir/$WORK_DIR_NAME"
    rm -rf "$work_dir"
    mkdir -p "$work_dir/new" "$work_dir/old"
    for entry in "$source_dir"/*; do
        [[ $(basename "$entry") == "$SETTINGS_NAME" ]] && continue
        cp -R "$entry" "$work_dir/new/"
    done
}

# Replaces each Claude home entry the payload owns, moving the old one aside first.
swap_entries() {
    local staged name dest
    for staged in "$work_dir/new"/*; do
        name="$(basename "$staged")"
        dest="$claude_dir/$name"
        if [[ -e $dest || -L $dest ]]; then
            mv "$dest" "$work_dir/old/$name"
        fi
        mv "$staged" "$dest" || fail "could not move $name into $claude_dir"
    done
}

# Puts back each entry a stopped swap moved aside and did not replace. Without hooks/, the session-start
# hook could not repair the home at the next session.
restore_entries() {
    local old dest
    for old in "$work_dir/old"/*; do
        dest="$claude_dir/$(basename "$old")"
        [[ -e $dest || -L $dest ]] || mv "$old" "$dest"
    done
}

# The tracked settings.json names each hook by a placeholder, which arguments may follow, because the
# Claude home is known only here: {{HOOK:<name>}} runs hooks/<name>.sh. The agent-dashboard hook names
# the binary where the dashboard's install-and-add line puts it (~/.local/bin), the same for every
# Claude home of the user.
resolve_hook_placeholders() {
    jq --arg hook_dir "$claude_dir/hooks" \
        --arg agent_dashboard_hook "\"$HOME/.local/bin/agent-dashboard\" hook" \
        'walk(if type == "string" then
            gsub("\\{\\{HOOK:(?<name>[a-z0-9-]+)\\}\\}"; "bash \"\($hook_dir)/\(.name).sh\"")
            | gsub("\\{\\{AGENT_DASHBOARD_HOOK\\}\\}"; $agent_dashboard_hook)
        else . end)' "$1"
}

# Enforces the tracked settings.json keys onto the Claude home's settings.json, keeping every key the
# user set that the tracked file leaves out.
merge_settings() {
    local tracked="$source_dir/$SETTINGS_NAME" target="$claude_dir/$SETTINGS_NAME"
    [[ -f $tracked ]] || return 0
    local current=/dev/null resolved="$work_dir/settings.resolved.json" merged="$work_dir/settings.merged.json"
    resolve_hook_placeholders "$tracked" > "$resolved"
    if [[ -f $target ]]; then
        current="$target"
        # Its env can hold secrets, so the merged file starts as a copy that carries the mode.
        cp -p "$target" "$merged"
        chmod u+w "$merged"
    fi
    if ! jq -s --slurpfile tracked "$resolved" '(.[0] // {}) * $tracked[0]' < "$current" > "$merged"; then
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
    ensure_claude_dir
    trap cleanup EXIT
    take_lock
    stage_payload
    swap_entries
    merge_settings
    stamp_commit
}

main "$@"
