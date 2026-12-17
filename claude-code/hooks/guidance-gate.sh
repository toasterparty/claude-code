#!/usr/bin/env bash
# PreToolUse hook (Linux/MacOS): deny a file tool call whose path triggers a guidance file not yet in
# the calling context, per guidance-triggers.tsv. A model busy with the work misses a "read X before Y"
# precondition often enough to need enforcing. The denial carries each file's full text, so the retry
# passes without a separate read, and the rules apply before the first write rather than after it.
#
# Every change here is mirrored in guidance-gate.ps1, and test/guidance-gate-cases.tsv must pass on both.

HOOK_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
CLAUDE_HOME="$HOOK_DIR/.."
TRIGGER_TABLE="$HOOK_DIR/guidance-triggers.tsv"

# Claude Code runs the hook of each call in a response as the response streams in, before the result
# of a sibling call reaches the transcript, so the transcript cannot show that a sibling already
# carries a file. A marker per session, agent, and file stands in for it: the call that makes the
# marker carries the text, and a call finding it made names the file in one line. A marker counts for
# MARKER_TTL_S only, so a file that a compaction later drops is delivered again.
MARKER_STATE_DIR="$( cd -- "$HOOK_DIR/.." &> /dev/null && pwd )/guidance-gate"
MARKER_TTL_S=60
# A session directory goes once nothing in it changed for SESSION_STALE_S, checked at most once per
# PRUNE_INTERVAL_S. Its markers expired long before.
PRUNE_INTERVAL_S=3600
SESSION_STALE_S=3600
ID_PATTERN='^[A-Za-z0-9_-]+$'
EPOCH_PATTERN='^[0-9]+$'

# A read breaks no rule, so it passes with the text as context, unless the text would reach the model
# cut short: Claude Code shows only a preview of a hook's context of HOOK_CONTEXT_MAX_CHARS or more.
CONTEXT_TOOL='Read'
HOOK_CONTEXT_MAX_CHARS=10000

REASON_HEADER='This call triggers guidance not yet in context. The full text of each file follows (paths relative to the Claude home directory, beside CLAUDE.md), so no separate read is needed: apply it, then retry this call.'
CONTEXT_HEADER='This call triggers guidance not yet in context. The full text of each file follows (paths relative to the Claude home directory, beside CLAUDE.md): apply it.'
REASON_ELSEWHERE='The text of %s came with another call of this response, in its denial or as its context: apply it, then retry this call.'

# Prints each guidance file the call triggers, once, in table order.
find_triggered_guidance() {
    # The table's patterns use / as the separator.
    local tool="$1" path="${2//\\//}" tools pattern exempt files

    [[ -n $tool && -n $path ]] || return 0
    while IFS=$'\t' read -r tools pattern exempt files; do
        if [[ -z $tools || $tools == \#* || ",$tools," != *",$tool,"* ]]; then
            continue
        fi
        path_matches "$path" "$pattern" || continue
        if [[ $exempt != - ]] && path_matches "$path" "$exempt"; then
            continue
        fi
        files="${files%$'\r'}"
        printf '%s\n' "${files//,/$'\n'}"
    done < "$TRIGGER_TABLE" | awk '!seen[$0]++'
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
# Case-insensitive like the .ps1 twin, through tolower since mawk lacks IGNORECASE.
file_holds_guidance() {
    SENTINEL="$2" PATTERN="$3" awk '
        BEGIN { sentinel = tolower(ENVIRON["SENTINEL"]); pattern = tolower(ENVIRON["PATTERN"]) }
        { line = tolower($0) }
        (sentinel != "" && index(line, sentinel)) || line ~ pattern { found = 1; exit }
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

# Prints the epoch a file last changed at, under GNU and BSD stat alike, or fails where it is absent.
fetch_modified_at() {
    stat -c %Y -- "$1" 2>/dev/null || stat -f %m -- "$1" 2>/dev/null
}

# Makes the marker where none stands, or where one stands expired, and fails where another call made
# it within MARKER_TTL_S, so of concurrent calls exactly one carries the file. A marker that cannot be
# made at all counts as taken: delivering a file twice costs less than never delivering it.
try_take_marker() {
    local path="$1" now="$2" made_at
    if [[ -e $path ]]; then
        made_at="$(fetch_modified_at "$path")" || made_at=''
        if [[ ! $made_at =~ $EPOCH_PATTERN ]] || ((now - made_at >= MARKER_TTL_S)); then
            rm -f -- "$path"
        fi
    fi
    ( set -o noclobber; : > "$path" ) 2>/dev/null && return 0
    [[ ! -e $path ]]
}

# Removes stale session directories, at most once per PRUNE_INTERVAL_S. A directory's last change is the
# newest time of it and its agent directories, which change as markers come and go.
remove_stale_sessions() {
    local now="$1" sessions_dir="$MARKER_STATE_DIR/sessions" pruned_at modified_at entry id
    local -A newest=()
    pruned_at="$(cat -- "$MARKER_STATE_DIR/pruned_at" 2>/dev/null)" || pruned_at=''
    if [[ $pruned_at =~ $EPOCH_PATTERN ]] && ((now - pruned_at < PRUNE_INTERVAL_S)); then
        return 0
    fi
    [[ -d $sessions_dir ]] || return 0
    { printf '%s\n' "$now" > "$MARKER_STATE_DIR/pruned_at"; } 2>/dev/null || return 0
    while read -r modified_at entry; do
        id="${entry%%/*}"
        modified_at="${modified_at%.*}"
        [[ $id =~ $ID_PATTERN && -d $sessions_dir/$id ]] || continue
        if ((modified_at > ${newest[$id]:-0})); then
            newest[$id]=$modified_at
        fi
    done < <(find "$sessions_dir" -mindepth 1 -maxdepth 2 -printf '%T@ %P\n' 2>/dev/null)
    for id in "${!newest[@]}"; do
        ((now - newest[$id] >= SESSION_STALE_S)) || continue
        rm -rf -- "${sessions_dir:?}/${id:?}"
    done
}

# Prints the directory of the calling context's markers, made if absent, or nothing where the request
# names no usable session, which leaves every call to carry its files.
ensure_marker_dir() {
    local session_id="$1" agent_id="${2:-main}" now="$3" dir
    [[ $session_id =~ $ID_PATTERN && $agent_id =~ $ID_PATTERN ]] || return 0
    remove_stale_sessions "$now"
    dir="$MARKER_STATE_DIR/sessions/$session_id/$agent_id"
    mkdir -p -- "$dir" 2>/dev/null || true
    printf '%s' "$dir"
}

# Sets GUIDANCE_BODY to the text of each triggered file not yet in context that this call carries, and
# GUIDANCE_ELSEWHERE to each such file another call of the response carries. A file missing from the
# Claude home is skipped.
build_guidance() {
    local transcript="$1" agent_id="$2" marker_dir="$3" now="$4" relative text
    shift 4
    GUIDANCE_BODY=''
    GUIDANCE_ELSEWHERE=()

    for relative in "$@"; do
        text="$(cat -- "$CLAUDE_HOME/$relative" 2>/dev/null)" || continue
        if guidance_in_context "$transcript" "$agent_id" "$(calc_sentinel "$text")" "$(calc_read_pattern "$relative")"; then
            continue
        fi
        if [[ -n $marker_dir ]] && ! try_take_marker "$marker_dir/${relative//\//--}" "$now"; then
            GUIDANCE_ELSEWHERE+=("$relative")
            continue
        fi
        GUIDANCE_BODY+=$'\n\n'"File: $relative"$'\n\n'"$text"
    done
}

# Prints the denial reason for what build_guidance found, or nothing when it found nothing.
build_denial_reason() {
    local reason='' files
    if [[ -n $GUIDANCE_BODY ]]; then
        reason="$REASON_HEADER$GUIDANCE_BODY"
    fi
    if [[ ${#GUIDANCE_ELSEWHERE[@]} -gt 0 ]]; then
        printf -v files '%s, ' "${GUIDANCE_ELSEWHERE[@]}"
        printf -v files "$REASON_ELSEWHERE" "${files%, }"
        reason="${reason:+$reason$'\n\n'}$files"
    fi
    printf '%s' "$reason"
}

main() {
    command -v jq >/dev/null 2>&1 || { echo "Error: 'jq' not found" >&2; exit 1; }

    local request tool path transcript agent_id session_id marker_dir now context reason
    local -a triggered
    request="$(cat)"
    tool="$(printf '%s' "$request" | jq -r '.tool_name // ""')"
    tool="${tool%$'\r'}"
    path="$(printf '%s' "$request" | jq -r '.tool_input | .file_path // .notebook_path // .path // ""')"
    mapfile -t triggered < <(find_triggered_guidance "$tool" "${path%$'\r'}")
    [[ ${#triggered[@]} -gt 0 ]] || return 0

    transcript="$(printf '%s' "$request" | jq -r '.transcript_path // ""')"
    agent_id="$(printf '%s' "$request" | jq -r '.agent_id // ""')"
    agent_id="${agent_id%$'\r'}"
    session_id="$(printf '%s' "$request" | jq -r '.session_id // ""')"
    printf -v now '%(%s)T' -1
    marker_dir="$(ensure_marker_dir "${session_id%$'\r'}" "$agent_id" "$now")"
    build_guidance "${transcript%$'\r'}" "$agent_id" "$marker_dir" "$now" "${triggered[@]}"

    # No permissionDecision, so the read still meets every permission check it would have met.
    if [[ $tool == "$CONTEXT_TOOL" ]]; then
        [[ -n $GUIDANCE_BODY ]] || return 0
        context="$CONTEXT_HEADER$GUIDANCE_BODY"
        if [[ ${#context} -lt $HOOK_CONTEXT_MAX_CHARS ]]; then
            jq -cn --arg context "$context" '{hookSpecificOutput: {hookEventName: "PreToolUse", additionalContext: $context}}'
            return
        fi
    fi

    reason="$(build_denial_reason)"
    [[ -n $reason ]] || return 0
    jq -cn --arg reason "$reason" \
        '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $reason}}'
}

# Sourcing loads the policy without consuming stdin, which is how the tests drive it.
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    set -euo pipefail
    main
fi
