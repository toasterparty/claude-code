#!/usr/bin/env bash
# SessionStart hook (Linux/MacOS): title the session with its directory name, and update the deployed
# config when it lags main. The deploy stamps its commit beside hooks/.
#
# With --context-part N it does neither, and instead loads part N of the session context. That is the
# project memory in <repo>/.agent/AGENTS.md, which Claude Code itself loads only once a file under
# .agent/ is read, then the doc index in <repo>/.agent/doc/index.md, which sessions skipped when told
# to read it, then the tracked governance doc in <repo>/doc/maintainer/governance.md, which
# practices/governance.md makes mandatory reading, then the user's personal governance, from
# `agent-dashboard governance` in a project on the dashboard and from <repo>/.agent/governance.md
# elsewhere, then the project settings `agent-dashboard settings` prints where any is set, and last,
# in a main session only, the guidance files the repo's paths trigger in guidance-triggers.tsv, so
# guidance-gate need not deny the session's first triggering call. The root AGENTS.md loads natively
# through pluginConfigs in settings.json, so printing it here would load it twice. Claude Code shows
# the model only a preview of one hook run's context beyond HOOK_CONTEXT_MAX_CHARS, so settings.json
# runs this hook once per part. The repo's own sections lead, so a repo that overfills every part
# loses guidance, which guidance-gate still gives, before them.
#
# Every change here is mirrored in session-start.ps1, and test/session-start-cases.tsv must pass on both.

HOOK_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
CLAUDE_HOME=$( cd -- "$HOOK_DIR/.." &> /dev/null && pwd )
DEPLOYED_COMMIT_FILE="$CLAUDE_HOME/.deployed-commit"
UPDATE_SCRIPT="$CLAUDE_HOME/deploy/update-config.sh"
LATEST_COMMIT_URL='https://api.github.com/repos/toasterparty/claude-code/commits/main'
FETCH_TIMEOUT_S=3
SHORT_SHA_LEN=7
GOVERNANCE_LABEL='governance doc: agent authority in each domain, as practices/governance.md describes'
PERSONAL_GOVERNANCE_LABEL="personal governance doc: each row replaces the governance doc's row for the same domain"
EFFECTIVE_GOVERNANCE_LABEL="effective governance: the user's personal doc where they keep one, each of whose rows replaces the governance doc's row for the same domain, then the level each domain holds in this project and what sets it, which binds where the docs differ, except that in a project with neither doc an unset domain follows practices/decisions.md alone. This project is on the agent-dashboard: read practices/agenda.md before running a skill, asking a question, or reporting a task done"
UNREAD_GOVERNANCE_LINE='The personal governance could not be read. Hold every domain at Supervised or lower until "agent-dashboard governance" answers.'
PROJECT_SETTINGS_LABEL='project settings: the validation to run before reporting done, the references to know, and the build and host limits to keep'
DOC_INDEX_LABEL='doc index: read each doc when its line says a task needs it'
TRIGGER_TABLE="$HOOK_DIR/guidance-triggers.tsv"
GUIDANCE_LABEL='guidance file: rules for work on the paths that trigger it in hooks/guidance-triggers.tsv'

# What agent-dashboard exits with outside every project, and what run_dashboard returns where the
# command is not installed.
EXIT_NOT_A_PROJECT=4
EXIT_NO_COMMAND=127

# A longer context reaches the model as a preview while the transcript keeps the whole text, where
# guidance-gate would count the rest as read.
HOOK_CONTEXT_MAX_CHARS=10000

# A resumed session already holds the context it loaded at its start.
CONTEXT_SOURCES='^(startup|clear|compact)$'
DRIFT_SOURCES='^startup$'

# Claude Code applies a hook's sessionTitle only on these sources.
TITLE_SOURCES='^(startup|resume|fork)$'

# Prints the working directory's name as the session title, or nothing when the session already
# has a custom title (a --name or /rename the user chose) or the directory has no name.
calc_session_title() {
    local cwd="${1//\\//}" existing_title="$2"
    [[ -n $existing_title ]] && return
    cwd="${cwd%/}"
    printf '%s' "${cwd##*/}"
}

resolve_repo_root() {
    local cwd="$1"
    git -C "$cwd" rev-parse --show-toplevel 2>/dev/null || printf '%s' "$cwd"
}

fetch_file_section() {
    local path="$1" label="$2"
    [[ -f $path ]] || return 0
    printf 'Contents of %s (%s):\n\n%s' "$path" "$label" "$(<"$path")"
}

# Prints what `agent-dashboard <subcommand>` prints in the repo root, and returns its exit code.
run_dashboard() {
    local root="$1" subcommand="$2"
    command -v agent-dashboard >/dev/null 2>&1 || return "$EXIT_NO_COMMAND"
    (cd -- "$root" && agent-dashboard "$subcommand" 2>/dev/null)
}

calc_command_section() {
    local subcommand="$1" label="$2" output="$3"
    [[ -n $output ]] || return 0
    printf 'Output of agent-dashboard %s (%s):\n\n%s' "$subcommand" "$label" "$output"
}

# Prints the user's personal governance. A doc on disk counts only where no dashboard holds the
# project, since an agent could have written it. A failure that leaves the personal doc unknown
# leaves unknown what the user withheld, so it caps every domain.
fetch_personal_governance_section() {
    local root="$1" output status=0
    output="$(run_dashboard "$root" governance)" || status=$?
    case $status in
        0) calc_command_section governance "$EFFECTIVE_GOVERNANCE_LABEL" "$output" ;;
        "$EXIT_NOT_A_PROJECT" | "$EXIT_NO_COMMAND")
            fetch_file_section "$root/.agent/governance.md" "$PERSONAL_GOVERNANCE_LABEL"
            ;;
        *) printf '%s' "$UNREAD_GOVERNANCE_LINE" ;;
    esac
}

fetch_settings_section() {
    local root="$1" output
    output="$(run_dashboard "$root" settings)" || return 0
    calc_command_section settings "$PROJECT_SETTINGS_LABEL" "$output"
}

# Prints a section, a header line ending in a colon, a blank line, and a body, NUL-terminated. A
# section of HOOK_CONTEXT_MAX_CHARS or more is printed instead as chunks of whole lines under that,
# each headed by the section's header with the range of lines it holds. A line too long for a chunk
# of its own is cut into as many chunks as it fills.
calc_section_chunks() {
    local section="$1"
    if (( ${#section} < HOOK_CONTEXT_MAX_CHARS )); then
        printf '%s\0' "$section"
        return
    fi

    local header="${section%%:$'\n\n'*}" body="${section#*:$'\n\n'}" line
    local -a lines=() pieces=() piece_lines=()
    while IFS= read -r line; do
        lines+=("$line")
    done <<<"$body"
    local line_count=${#lines[@]}
    local widest_header="$header, lines $line_count-$line_count of $line_count:"$'\n\n'
    local budget=$((HOOK_CONTEXT_MAX_CHARS - 1 - ${#widest_header})) number start

    for ((number = 1; number <= line_count; number++)); do
        line="${lines[number - 1]}"
        for ((start = 0; start == 0 || start < ${#line}; start += budget)); do
            pieces+=("${line:start:budget}")
            piece_lines+=("$number")
        done
    done

    local chunk_format='%s, lines %s-%s of %s:\n\n%s\0' chunk='' first=0 idx
    for ((idx = 0; idx < ${#pieces[@]}; idx++)); do
        if (( first > 0 && ${#chunk} + 1 + ${#pieces[idx]} <= budget )); then
            chunk+=$'\n'"${pieces[idx]}"
            continue
        fi
        if (( first > 0 )); then
            printf "$chunk_format" "$header" "$first" "${piece_lines[idx - 1]}" "$line_count" "$chunk"
        fi
        first=${piece_lines[idx]}
        chunk="${pieces[idx]}"
    done
    printf "$chunk_format" "$header" "$first" "${piece_lines[idx - 1]}" "$line_count" "$chunk"
}

# Prints the repo's own context sections in load order, each NUL-terminated and under
# HOOK_CONTEXT_MAX_CHARS.
fetch_own_sections() {
    local root="$1" section
    for section in \
        "$(fetch_file_section "$root/.agent/AGENTS.md" 'project memory')" \
        "$(fetch_file_section "$root/.agent/doc/index.md" "$DOC_INDEX_LABEL")" \
        "$(fetch_file_section "$root/doc/maintainer/governance.md" "$GOVERNANCE_LABEL")" \
        "$(fetch_personal_governance_section "$root")" \
        "$(fetch_settings_section "$root")"; do
        [[ -n $section ]] || continue
        calc_section_chunks "$section"
    done
}

# Prints the paths a session in the repo is likely to touch: the root itself, since guidance-gate
# matches absolute paths and the root may lie under another repo's .agent/git/, then the tracked paths,
# the top-level entries, which name an untracked .agent too, and the untracked .agent/scripts/ without
# its data/. The rest of .agent/ is left to guidance-gate, because scratch files come in languages the
# repo does not use.
fetch_repo_paths() {
    local root="$1"
    printf '%s/\n' "${root//\\//}"
    git -C "$root" -c core.quotePath=false ls-files 2>/dev/null || true
    ls -A -- "$root" 2>/dev/null || true
    find "$root/.agent/scripts/" -path '*/.agent/scripts/data' -prune -o -type f -print 2>/dev/null || true
}

# Prints each guidance file a path among the newline-separated paths triggers, once, in table order.
# Every tool counts, since the session may read, search, or edit any of them.
find_repo_guidance() {
    local paths="$1" tools pattern exempt files matched

    while IFS=$'\t' read -r tools pattern exempt files; do
        if [[ -z $tools || $tools == \#* ]]; then
            continue
        fi
        matched="$(grep -Ei -- "$pattern" <<<"$paths")" || continue
        if [[ $exempt != - ]]; then
            grep -Eivq -- "$exempt" <<<"$matched" || continue
        fi
        files="${files%$'\r'}"
        printf '%s\n' "${files//,/$'\n'}"
    done < "$TRIGGER_TABLE" | awk '!seen[$0]++'
}

# Prints part N, numbered from 1, of the sections packed whole into parts shorter than
# HOOK_CONTEXT_MAX_CHARS, each section in the first part with room for it, in order within a part.
# A section too long for a part of its own is left out.
calc_context_part() {
    local wanted="$1" section part len joined=''
    local -a part_lens=()
    shift

    for section in "$@"; do
        if [[ -z $section ]] || (( ${#section} >= HOOK_CONTEXT_MAX_CHARS )); then
            continue
        fi
        for ((part = 1; ; part++)); do
            len=${part_lens[part]:-0}
            (( len == 0 || len + 2 + ${#section} < HOOK_CONTEXT_MAX_CHARS )) && break
        done
        part_lens[part]=$((len + (len > 0 ? 2 : 0) + ${#section}))
        (( part == wanted )) || continue
        joined+="${joined:+$'\n\n'}$section"
    done
    printf '%s' "$joined"
}

# Prints part N of the repo's own sections followed, where is_main_session is 1, by its guidance.
fetch_context_part() {
    local root="$1" wanted="$2" is_main_session="$3" section relative
    local -a sections=()

    while IFS= read -r -d '' section; do
        sections+=("$section")
    done < <(fetch_own_sections "$root")
    if [[ $is_main_session == 1 ]]; then
        while IFS= read -r relative; do
            sections+=("$(fetch_file_section "$CLAUDE_HOME/$relative" "$GUIDANCE_LABEL")")
        done < <(find_repo_guidance "$(fetch_repo_paths "$root")")
    fi
    calc_context_part "$wanted" "${sections[@]}"
}

# An install that predates the stamp, or main unreachable, leaves a commit empty and the config alone.
is_behind() {
    local deployed="$1" latest="$2"
    [[ -n $deployed && -n $latest && $deployed != "$latest" ]]
}

# An empty failure means the update succeeded. The session already loaded the old config.
calc_update_message() {
    local deployed="$1" latest="$2" failure="$3"
    local from="${deployed:0:SHORT_SHA_LEN}" to="${latest:0:SHORT_SHA_LEN}"
    if [[ -z $failure ]]; then
        printf 'claude-code config updated from %s to %s, effective next session' "$from" "$to"
        return
    fi
    printf 'claude-code config deployed from %s, main is at %s, update failed: %s' "$from" "$to" "$failure"
}

fetch_latest_commit() {
    curl -fsS --max-time "$FETCH_TIMEOUT_S" "$LATEST_COMMIT_URL" 2>/dev/null | jq -r '.sha // empty' 2>/dev/null || true
}

# Prints why the update to a commit failed, or nothing when it succeeded.
try_update_config() {
    local commit="$1" errors status
    errors="$(bash "$UPDATE_SCRIPT" --commit "$commit" --claude-dir "$CLAUDE_HOME" 2>&1 >/dev/null)" && return
    status=$?
    errors="${errors%$'\n'}"
    errors="${errors##*$'\n'}"
    printf '%s' "${errors#Error: }"
    [[ -n $errors ]] || printf 'update-config.sh exited %s' "$status"
}

# A subagent gets no guidance: its brief carries what it needs, and guidance-gate gives it the rest.
start_context_part() {
    local request="$1" wanted="$2" source cwd is_main_session=1 context
    source="$(printf '%s' "$request" | jq -r '.source // ""')"
    cwd="$(printf '%s' "$request" | jq -r '.cwd // ""')"
    if [[ ! $source =~ $CONTEXT_SOURCES || -z $cwd ]]; then
        return
    fi
    [[ -z "$(printf '%s' "$request" | jq -r '.agent_id // ""')" ]] || is_main_session=0

    context="$(fetch_context_part "$(resolve_repo_root "$cwd")" "$wanted" "$is_main_session")"
    [[ -n $context ]] || return 0
    jq -cn --arg context "$context" '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $context}}'
}

main() {
    command -v jq >/dev/null 2>&1 || { echo "Error: 'jq' not found" >&2; exit 1; }

    local context_part=''
    while [[ $# -gt 0 ]]; do
        case $1 in
            --context-part)
                context_part="${2:-}"
                [[ $context_part =~ ^[1-9][0-9]*$ ]] || { echo "Error: --context-part '$context_part' is not a part number" >&2; exit 1; }
                shift 2
                ;;
            *) echo "Error: unknown argument '$1'" >&2; exit 1 ;;
        esac
    done
    if [[ -n $context_part ]]; then
        start_context_part "$(cat)" "$context_part"
        return
    fi

    local request source cwd message='' deployed='' latest='' title=''
    request="$(cat)"
    source="$(printf '%s' "$request" | jq -r '.source // ""')"
    cwd="$(printf '%s' "$request" | jq -r '.cwd // ""')"

    if [[ $source =~ $TITLE_SOURCES ]]; then
        title="$(calc_session_title "$cwd" "$(printf '%s' "$request" | jq -r '.session_title // ""')")"
    fi

    if [[ $source =~ $DRIFT_SOURCES && -f $DEPLOYED_COMMIT_FILE ]]; then
        deployed="$(tr -d '[:space:]' < "$DEPLOYED_COMMIT_FILE")"
        latest="$(fetch_latest_commit)"
        if is_behind "$deployed" "$latest"; then
            message="$(calc_update_message "$deployed" "$latest" "$(try_update_config "$latest")")"
        fi
    fi

    if [[ -z $message && -z $title ]]; then
        return
    fi
    jq -cn --arg message "$message" --arg title "$title" '
        (if $title != "" then {hookSpecificOutput: {hookEventName: "SessionStart", sessionTitle: $title}} else {} end)
        + (if $message != "" then {systemMessage: $message} else {} end)'
}

# Sourcing loads the policy without consuming stdin, which is how the tests drive it.
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    set -euo pipefail
    main "$@"
fi
