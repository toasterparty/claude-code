#!/usr/bin/env bash
# Asserts guidance-gate.sh against test/guidance-gate-cases.tsv and the transcript fixtures below.
# Run run-guidance-gate-tests.ps1 for the .ps1 twin.
set -euo pipefail
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
TOP_DIR=$( git -C "$SCRIPT_DIR" rev-parse --show-toplevel )
HOOK="$TOP_DIR/claude-code/hooks/guidance-gate.sh"

source "$HOOK"

total=0
failed=0

check() {
    local expected="$1" actual="$2" label="$3"
    total=$((total + 1))
    if [[ $actual != "$expected" ]]; then
        failed=$((failed + 1))
        printf 'FAIL expected=%s actual=%s : %s\n' "$expected" "$actual" "$label"
    fi
}

while IFS=$'\t' read -r expected tool path; do
    if [[ -z $expected || $expected == \#* ]]; then
        continue
    fi
    path="${path%$'\r'}"

    actual="$(find_triggered_guidance "$tool" "${path:-}" | tr -d '\r' | paste -sd, -)"
    check "$expected" "${actual:--}" "$tool ${path:-<no path>}"
done < "$SCRIPT_DIR/guidance-gate-cases.tsv"

sentinel_of() {
    calc_sentinel "$(cat -- "$CLAUDE_HOME/$1")"
}

# Every file the table names exists and opens on a line no other guidance file shares.
mapfile -t guidance_files < <(grep -v '^#' "$TRIGGER_TABLE" | cut -f4 | tr -d '\r' | tr ',' '\n' | grep . | sort -u)
declare -A seen_sentinels=()
for relative in "${guidance_files[@]}"; do
    sentinel="$(sentinel_of "$relative")"
    check 1 "$([[ ${#sentinel} -ge 25 && -z ${seen_sentinels[$sentinel]:-} ]] && echo 1 || echo 0)" "$relative opens on a distinctive line"
    seen_sentinels[$sentinel]=1
done

FIXTURE_DIR="$(mktemp -d)"
trap 'rm -rf "$FIXTURE_DIR"' EXIT

common_sentinel="$(sentinel_of languages/common.md)"
c_sentinel="$(sentinel_of languages/c.md)"
common_pattern="$(calc_read_pattern languages/common.md)"
agenda_pattern="$(calc_read_pattern practices/agenda.md)"

cat >"$FIXTURE_DIR/read.jsonl" <<'EOF'
{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Read","input":{"file_path":"C:\\Users\\x\\.claude\\languages\\common.md"}}]}}
EOF
cat >"$FIXTURE_DIR/project-agenda.jsonl" <<'EOF'
{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Read","input":{"file_path":"/repo/.agent/doc/agenda.md"}}]}}
EOF
# The name appears in prose and as a search target, neither of which puts the content in context.
cat >"$FIXTURE_DIR/mention.jsonl" <<'EOF'
{"type":"user","message":{"content":"did you read common.md before the fix?"}}
{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Read","input":{"file_path":"/repo/src/main.c"}}]}}
{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Grep","input":{"path":"/repo/languages","pattern":"common.md"}}]}}
EOF
# A shell read leaves the file's text in a tool_result, never a file_path.
jq -cn --arg text "$(cat -- "$CLAUDE_HOME/languages/common.md")" \
    '{type: "user", message: {content: [{type: "tool_result", content: $text}]}}' >"$FIXTURE_DIR/cat.jsonl"

in_context() {
    if guidance_in_context "$1" "${4:-}" "$2" "$3"; then echo 1; else echo 0; fi
}

check 1 "$(in_context "$FIXTURE_DIR/read.jsonl" "$common_sentinel" "$common_pattern")" 'a Windows read of common.md'
check 1 "$(in_context "$FIXTURE_DIR/cat.jsonl" "$common_sentinel" "$common_pattern")" 'common.md read through a shell'
check 0 "$(in_context "$FIXTURE_DIR/mention.jsonl" "$common_sentinel" "$common_pattern")" 'a transcript that only names common.md'
check 0 "$(in_context "$FIXTURE_DIR/mention.jsonl" '' "$common_pattern")" 'a missing file leaves no empty sentinel matching everything'
check 0 "$(in_context "$FIXTURE_DIR/project-agenda.jsonl" '' "$agenda_pattern")" 'reading the project agenda is not reading the agenda practice'
check 1 "$(in_context "$FIXTURE_DIR/absent.jsonl" "$common_sentinel" "$common_pattern")" 'an unreadable transcript fails open'
check 1 "$(in_context "$FIXTURE_DIR" "$common_sentinel" "$common_pattern")" 'a directory as transcript fails open'

cat >"$FIXTURE_DIR/read-cased.jsonl" <<'EOF'
{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Read","input":{"file_path":"C:\\Users\\x\\.claude\\Languages\\Common.md"}}]}}
EOF
check 1 "$(in_context "$FIXTURE_DIR/read-cased.jsonl" "$common_sentinel" "$common_pattern")" 'a read of common.md under other casing'

run_gate() {
    jq -cn --arg tool "$1" --arg path "$2" --arg transcript "$3" --arg agent_id "${4:-}" --arg field "${5:-file_path}" \
        '{tool_name: $tool, tool_input: {($field): $path}, transcript_path: $transcript, agent_id: $agent_id}' \
        | bash "$HOOK"
}
denial_holds() {
    local output="$1" sentinel="$2" reason
    reason="$(printf '%s' "$output" | jq -r '.hookSpecificOutput.permissionDecisionReason' | tr -d '\r')"
    if [[ $reason == *"$sentinel"* ]]; then echo 1; else echo 0; fi
}

denial="$(run_gate Edit /repo/src/main.c "$FIXTURE_DIR/mention.jsonl")"
check 1 "$(denial_holds "$denial" "$common_sentinel")" 'a first C edit is denied with common.md'
check 1 "$(denial_holds "$denial" "$c_sentinel")" 'a first C edit is denied with c.md'
denial="$(run_gate Edit /repo/src/main.c "$FIXTURE_DIR/read.jsonl")"
check 0 "$(denial_holds "$denial" "$common_sentinel")" 'a C edit after reading common.md leaves it out'
check 1 "$(denial_holds "$denial" "$c_sentinel")" 'a C edit after reading common.md still carries c.md'

# The denial itself puts each file in context, so the retry passes.
jq -cn --arg text "PreToolUse:Edit hook error: $(run_gate Edit /repo/src/main.c "$FIXTURE_DIR/mention.jsonl" | jq -r '.hookSpecificOutput.permissionDecisionReason')" \
    '{type: "user", message: {content: [{type: "tool_result", content: $text}]}}' >"$FIXTURE_DIR/denial.jsonl"
check '' "$(run_gate Edit /repo/src/main.c "$FIXTURE_DIR/denial.jsonl")" 'the retry after a denial passes'
check '' "$(run_gate Read /repo/src/main.c "$FIXTURE_DIR/mention.jsonl")" 'a call triggering nothing passes'
check 1 "$(denial_holds "$(run_gate NotebookEdit /repo/a.py "$FIXTURE_DIR/mention.jsonl" '' notebook_path)" "$common_sentinel")" 'a notebook edit triggers by notebook_path'
check 1 "$(denial_holds "$(run_gate Grep /repo/.agent "$FIXTURE_DIR/mention.jsonl" '' path)" "$(sentinel_of practices/agent-dir.md)")" 'a search triggers by path'

# A subagent's call names its parent's transcript; only the subagent's own sidechain counts.
mkdir -p "$FIXTURE_DIR/mention/subagents" "$FIXTURE_DIR/read/subagents"
cp "$FIXTURE_DIR/read.jsonl" "$FIXTURE_DIR/mention/subagents/agent-sub.jsonl"
cp "$FIXTURE_DIR/mention.jsonl" "$FIXTURE_DIR/read/subagents/agent-sub.jsonl"
check 0 "$(denial_holds "$(run_gate Edit /repo/app.ts "$FIXTURE_DIR/mention.jsonl" sub)" "$common_sentinel")" 'a subagent that read common.md under an unread parent'
check 1 "$(denial_holds "$(run_gate Edit /repo/app.ts "$FIXTURE_DIR/read.jsonl" sub)" "$common_sentinel")" 'a subagent that never read common.md under a read parent'

# A main session's start loads the guidance its repo triggers, as session-start's parts recorded the
# way Claude Code records a SessionStart hook's context, so a later triggering call passes.
guided_repo="$FIXTURE_DIR/guided-repo"
mkdir -p "$guided_repo"
: > "$guided_repo/install.sh"
start_part_record() {
    printf '{"source":"startup","cwd":"%s"}' "$guided_repo" |
        bash "$TOP_DIR/claude-code/hooks/session-start.sh" --context-part "$1" |
        jq -c '{type: "attachment", attachment: {type: "hook_additional_context", hookName: "SessionStart", hookEvent: "SessionStart", content: [.hookSpecificOutput.additionalContext]}}'
}
for part in $(jq -r '.hooks.SessionStart[].hooks[].command | select(startswith("{{SESSION_START}} --context-part ")) | ltrimstr("{{SESSION_START}} --context-part ")' \
    "$TOP_DIR/claude-code/settings.json"); do
    start_part_record "$part"
done >"$FIXTURE_DIR/started.jsonl"
start_part_record 1 >"$FIXTURE_DIR/started-part-1.jsonl"
check '' "$(run_gate Edit "$guided_repo/install.sh" "$FIXTURE_DIR/started.jsonl")" 'an edit whose guidance the session start loaded passes'
denial="$(run_gate Edit "$guided_repo/install.sh" "$FIXTURE_DIR/started-part-1.jsonl")"
check 0 "$(denial_holds "$denial" "$common_sentinel")" 'a file a loaded part holds is left out of the denial'
check 1 "$(denial_holds "$denial" "$(sentinel_of languages/bash.md)")" 'a file no loaded part holds is still denied'

# A transcript the hook cannot find fails open, so a garbled non-ASCII path would allow this call.
accented_dir="$FIXTURE_DIR/caf"$'\xc3\xa9'
mkdir -p "$accented_dir"
cp "$FIXTURE_DIR/mention.jsonl" "$accented_dir/mention.jsonl"
check 1 "$(denial_holds "$(run_gate Edit /repo/app.ts "$accented_dir/mention.jsonl")" "$common_sentinel")" 'a transcript under a non-ASCII path is read'

# A fork inherits the parent's transcript up to its branch point without copying it, and the parent
# reads common.md at u2.
cat >"$FIXTURE_DIR/fork.jsonl" <<'EOF'
{"uuid":"u1","type":"user","message":{"content":"hi"}}
{"uuid":"u2","type":"assistant","message":{"content":[{"type":"tool_use","name":"Read","input":{"file_path":"/x/languages/common.md"}}]}}
{"uuid":"u3","type":"user","message":{"content":"bye"}}
EOF
mkdir -p "$FIXTURE_DIR/fork/subagents"
for branch in u1 u2; do
    printf '{"type":"fork-context-ref","parentLastUuid":"%s"}\n{"type":"user","message":{"content":"probe"}}\n' "$branch" \
        >"$FIXTURE_DIR/fork/subagents/agent-$branch.jsonl"
done
check 1 "$(in_context "$FIXTURE_DIR/fork.jsonl" "$common_sentinel" "$common_pattern" u2)" 'a fork branched after the parent read common.md'
check 0 "$(in_context "$FIXTURE_DIR/fork.jsonl" "$common_sentinel" "$common_pattern" u1)" 'a fork branched before the parent read common.md'

printf '%s/%s passed\n' "$((total - failed))" "$total"
[[ $failed -eq 0 ]]
