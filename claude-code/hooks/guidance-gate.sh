#!/usr/bin/env bash
# PreToolUse hook (Linux/MacOS): deny a file tool call whose path triggers a guidance file that is not
# yet in the calling context, per guidance-triggers.tsv. An instruction to read a file before some
# category of work is a precondition the model has to notice while busy with the work itself, and it
# misses one often enough to need enforcing here. The denial carries each file's full text and so puts
# it in context itself: the retry succeeds without a separate read, and each file fires at most once
# per context. Denying rather than adding context makes the rules apply before the first write, not
# after it.
#
# Every change here is mirrored in guidance-gate.ps1, and test/guidance-gate-cases.tsv must pass on both.

HOOK_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
CLAUDE_HOME="$HOOK_DIR/.."
TRIGGER_TABLE="$HOOK_DIR/guidance-triggers.tsv"

REASON_HEADER='This call triggers guidance not yet in context. The full text of each file follows (paths relative to the Claude home directory, beside CLAUDE.md), so no separate read is needed: apply it, then retry this call.'

# Prints each guidance file the call triggers, once, in table order.
find_triggered_guidance() {
    local tool="$1" path="${2//\\//}" table="${3:-$TRIGGER_TABLE}" tools pattern exempt files

    [[ -n $tool && -n $path ]] || return 0
    while IFS=$'\t' read -r tools pattern exempt files; do
        files="${files%$'\r'}"
        if [[ -z $tools || $tools == \#* || ",$tools," != *",$tool,"* ]]; then
            continue
        fi
        if path_matches "$path" "$pattern" && ! { [[ $exempt != - ]] && path_matches "$path" "$exempt"; }; then
            printf '%s\n' "${files//,/$'\n'}"
        fi
    done < "$table" | awk '!seen[$0]++'
}

path_matches() {
    local path="$1" pattern="$2" matched=1
    shopt -s nocasematch
    [[ $path =~ $pattern ]] && matched=0
    shopt -u nocasematch
    return $matched
}

# The first body line of a guidance file, cut before any character JSON escapes, so it appears
# verbatim in the transcript wherever the file's text does: a Read result, a cat result, or this
# hook's own denial.
calc_sentinel() {
    local text="$1" line

    while IFS= read -r line; do
        line="${line%$'\r'}"
        if [[ -z $line || $line == \#* ]]; then
            continue
        fi
        printf '%s' "${line%%[\"\\]*}"
        return
    done <<<"$text"
}

# A file tool call on the guidance file, matched by its directory and name, since a project may hold
# its own agenda.md or testing.md. JSON escapes a Windows separator as two backslashes.
calc_read_pattern() {
    local relative="$1" dir name
    dir="${relative%/*}"
    name="${relative##*/}"
    printf '"file_path":"[^"]*%s(/|\\\\\\\\)%s"' "$dir" "${name//./\\.}"
}

# One pass, so the file may be a pipe. ENVIRON rather than -v, which would unescape the pattern.
file_holds_guidance() {
    SENTINEL="$2" PATTERN="$3" awk '
        (ENVIRON["SENTINEL"] != "" && index($0, ENVIRON["SENTINEL"])) || $0 ~ ENVIRON["PATTERN"] { found = 1; exit }
        END { exit !found }
    ' "$1"
}

# The parent transcript's lines up to the message a fork branched at, which is the context the fork
# inherited without copying it into its own sidechain. Empty unless the sidechain is a fork's.
fork_inherited_lines() {
    local sidechain="$1" transcript="$2" branch_uuid

    branch_uuid="$(head -n 1 -- "$sidechain" \
        | jq -r 'select(.type == "fork-context-ref") | .parentLastUuid // empty' 2>/dev/null)" || true
    branch_uuid="${branch_uuid%$'\r'}"
    [[ -n $branch_uuid ]] || return 0
    sed "/\"uuid\":\"$branch_uuid\"/q" -- "$transcript"
}

# True when the calling context holds the guidance file's text or a file tool call on it. A subagent's
# call carries its parent's transcript_path plus its agent_id, and its own messages land in a sidechain
# transcript beside the parent's. An unreadable transcript counts as in context: failing open costs a
# missed file, where failing closed would deny every triggering call for the rest of the session.
guidance_in_context() {
    local transcript="$1" agent_id="$2" sentinel="$3" pattern="$4" sidechain

    [[ -f $transcript ]] || return 0
    if [[ -z $agent_id ]]; then
        file_holds_guidance "$transcript" "$sentinel" "$pattern"
        return
    fi

    sidechain="${transcript%.jsonl}/subagents/agent-$agent_id.jsonl"
    [[ -f $sidechain ]] || return 0
    file_holds_guidance "$sidechain" "$sentinel" "$pattern" && return 0
    file_holds_guidance <(fork_inherited_lines "$sidechain" "$transcript") "$sentinel" "$pattern"
}

# Prints the denial reason for the triggered files not yet in context, or nothing when every one is,
# or is missing from the Claude home.
build_denial_reason() {
    local transcript="$1" agent_id="$2" relative text body=''
    shift 2

    for relative in "$@"; do
        text="$(cat -- "$CLAUDE_HOME/$relative" 2>/dev/null)" || continue
        if guidance_in_context "$transcript" "$agent_id" "$(calc_sentinel "$text")" "$(calc_read_pattern "$relative")"; then
            continue
        fi
        body+=$'\n\n'"File: $relative"$'\n\n'"$text"
    done
    [[ -n $body ]] || return 0
    printf '%s%s' "$REASON_HEADER" "$body"
}

main() {
    command -v jq >/dev/null 2>&1 || { echo "Error: 'jq' not found" >&2; exit 1; }

    local request tool path transcript agent_id reason
    local -a triggered
    request="$(cat)"
    tool="$(printf '%s' "$request" | jq -r '.tool_name // ""')"
    path="$(printf '%s' "$request" | jq -r '.tool_input | .file_path // .notebook_path // .path // ""')"
    mapfile -t triggered < <(find_triggered_guidance "${tool%$'\r'}" "${path%$'\r'}")
    [[ ${#triggered[@]} -gt 0 ]] || return 0

    transcript="$(printf '%s' "$request" | jq -r '.transcript_path // ""')"
    agent_id="$(printf '%s' "$request" | jq -r '.agent_id // ""')"
    reason="$(build_denial_reason "${transcript%$'\r'}" "${agent_id%$'\r'}" "${triggered[@]}")"
    [[ -n $reason ]] || return 0
    jq -cn --arg reason "$reason" \
        '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $reason}}'
}

# Sourcing loads the policy without consuming stdin, which is how the tests drive it.
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    set -euo pipefail
    main
fi
