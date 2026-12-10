#!/usr/bin/env bash
# SessionStart hook (Linux/MacOS): title the session with its directory name, load the project memory
# in <repo>/.agent/AGENTS.md, which Claude Code itself loads only once a file under .agent/ is read,
# then the doc index in <repo>/.agent/doc/index.md, which sessions skipped when told to read it, then
# the governance docs in <repo>/doc/maintainer/governance.md and <repo>/.agent/governance.md, which
# practices/governance.md makes mandatory reading, then the effective levels `agent-dashboard
# governance` prints where the dashboard answers, then the project settings `agent-dashboard settings`
# prints where any is set, and update the deployed config when it lags main.
# The deploy stamps its commit beside hooks/. The root AGENTS.md loads natively through pluginConfigs
# in settings.json, so printing it here would load it twice.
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
EFFECTIVE_GOVERNANCE_LABEL="effective governance levels: the level each domain holds in this project with the account's defaults, which binds where the docs differ"
PROJECT_SETTINGS_LABEL='project settings: the validation to run before reporting done, the references to know, and the build and host limits to keep'
DOC_INDEX_LABEL='doc index: read each doc when its line says a task needs it'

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
    printf 'Contents of %s (%s):\n\n%s' "$path" "$label" "$(cat "$path")"
}

fetch_repo_context() {
    local root="$1" section joined=''
    for section in \
        "$(fetch_file_section "$root/.agent/AGENTS.md" 'project memory')" \
        "$(fetch_file_section "$root/.agent/doc/index.md" "$DOC_INDEX_LABEL")" \
        "$(fetch_file_section "$root/doc/maintainer/governance.md" "$GOVERNANCE_LABEL")" \
        "$(fetch_file_section "$root/.agent/governance.md" "$PERSONAL_GOVERNANCE_LABEL")"; do
        [[ -n $section ]] || continue
        joined+="${joined:+$'\n\n'}$section"
    done
    printf '%s' "$joined"
}

# Prints what `agent-dashboard <subcommand>` prints in the repo root as a context section, or nothing
# where the command is missing or fails (the dashboard unreachable, the project not added) or prints
# nothing, which leaves the docs alone.
fetch_command_section() {
    local root="$1" subcommand="$2" label="$3" output
    command -v agent-dashboard >/dev/null 2>&1 || return 0
    output="$(cd -- "$root" && agent-dashboard "$subcommand" 2>/dev/null)" || return 0
    [[ -n $output ]] || return 0
    printf 'Output of agent-dashboard %s (%s):\n\n%s' "$subcommand" "$label" "$output"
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

main() {
    command -v jq >/dev/null 2>&1 || { echo "Error: 'jq' not found" >&2; exit 1; }

    local request source cwd root section context='' message='' deployed='' latest='' title=''
    request="$(cat)"
    source="$(printf '%s' "$request" | jq -r '.source // ""')"
    cwd="$(printf '%s' "$request" | jq -r '.cwd // ""')"

    if [[ $source =~ $TITLE_SOURCES ]]; then
        title="$(calc_session_title "$cwd" "$(printf '%s' "$request" | jq -r '.session_title // ""')")"
    fi

    if [[ $source =~ $CONTEXT_SOURCES && -n $cwd ]]; then
        root="$(resolve_repo_root "$cwd")"
        context="$(fetch_repo_context "$root")"
        section="$(fetch_command_section "$root" governance "$EFFECTIVE_GOVERNANCE_LABEL")"
        [[ -z $section ]] || context+="${context:+$'\n\n'}$section"
        section="$(fetch_command_section "$root" settings "$PROJECT_SETTINGS_LABEL")"
        [[ -z $section ]] || context+="${context:+$'\n\n'}$section"
    fi

    if [[ $source =~ $DRIFT_SOURCES && -f $DEPLOYED_COMMIT_FILE ]]; then
        deployed="$(tr -d '[:space:]' < "$DEPLOYED_COMMIT_FILE")"
        latest="$(fetch_latest_commit)"
        if is_behind "$deployed" "$latest"; then
            message="$(calc_update_message "$deployed" "$latest" "$(try_update_config "$latest")")"
        fi
    fi

    if [[ -z $context && -z $message && -z $title ]]; then
        return
    fi
    jq -cn --arg context "$context" --arg message "$message" --arg title "$title" '
        ({hookEventName: "SessionStart"}
            + (if $context != "" then {additionalContext: $context} else {} end)
            + (if $title != "" then {sessionTitle: $title} else {} end)) as $specific
        | (if $context != "" or $title != "" then {hookSpecificOutput: $specific} else {} end)
        + (if $message != "" then {systemMessage: $message} else {} end)'
}

# Sourcing loads the policy without consuming stdin, which is how the tests drive it.
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    set -euo pipefail
    main
fi
