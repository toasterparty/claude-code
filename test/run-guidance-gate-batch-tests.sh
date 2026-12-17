#!/usr/bin/env bash
# Asserts guidance-gate.sh against test/guidance-gate-batch-cases.tsv: several calls of one response,
# marker expiry and pruning, and reads passed with context, in a Claude home of its own. Run
# run-guidance-gate-batch-tests.ps1 for the .ps1 twin.
set -euo pipefail
shopt -s nullglob
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
TOP_DIR=$( git -C "$SCRIPT_DIR" rev-parse --show-toplevel )
RACERS=8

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

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT
home="$tmp_dir/home"
mkdir -p "$home"
cp -R "$TOP_DIR/claude-code/hooks" "$TOP_DIR/claude-code/languages" "$TOP_DIR/claude-code/practices" "$home/"
printf 'Read\t\\.big$\t-\tpractices/agenda.md\n' >> "$home/hooks/guidance-triggers.tsv"
hook="$home/hooks/guidance-gate.sh"
state="$home/guidance-gate"

mkdir -p "$tmp_dir/plain/subagents"
printf '%s\n' '{"type":"user","message":{"content":"hi"}}' > "$tmp_dir/plain.jsonl"
cp "$tmp_dir/plain.jsonl" "$tmp_dir/plain/subagents/agent-a1.jsonl"
printf '%s\n' '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Read","input":{"file_path":"/x/languages/common.md"}}]}}' > "$tmp_dir/common.jsonl"

build_request() {
    local tool="$1" path="$2" session="$3" agent="$4" transcript="$5"
    [[ $agent != - ]] || agent=''
    jq -cn --arg tool "$tool" --arg path "$path" --arg session "$session" --arg agent "$agent" \
        --arg transcript "$tmp_dir/$transcript.jsonl" \
        '{tool_name: $tool, tool_input: {file_path: $path}, session_id: $session, transcript_path: $transcript}
            + (if $agent == "" then {} else {agent_id: $agent} end)'
}

# Prints the outcome, the files carried, and the files named as carried elsewhere, tab-separated.
describe_output() {
    local output="$1" outcome text line carried='' elsewhere='-'
    if [[ -z $output ]]; then
        printf 'pass\t-\t-'
        return
    fi
    outcome="$(printf '%s' "$output" | jq -r '.hookSpecificOutput | .permissionDecision // (if .additionalContext then "context" else "unknown" end)')"
    text="$(printf '%s' "$output" | jq -r '.hookSpecificOutput | .permissionDecisionReason // .additionalContext')"
    while IFS= read -r line; do
        if [[ $line == 'File: '* ]]; then
            carried+="${carried:+,}${line#File: }"
        elif [[ $line =~ ^The\ text\ of\ (.+)\ came\ with\ another\ call ]]; then
            elsewhere="${BASH_REMATCH[1]//, /,}"
        fi
    done <<<"$text"
    printf '%s\t%s\t%s' "$outcome" "${carried:--}" "$elsewhere"
}

# Sets every marker, directory, and prune time under the state directory to seconds ago.
age_state() {
    local seconds="$1" then
    then=$(( $(date +%s) - seconds ))
    [[ -d $state ]] || return 0
    if [[ -f $state/pruned_at ]]; then
        printf '%s\n' "$then" > "$state/pruned_at"
    fi
    find "$state" -exec touch -d "@$then" {} +
}

list_sessions() {
    local names=() dir
    for dir in "$state/sessions"/*/; do
        dir="${dir%/}"
        names+=("${dir##*/}")
    done
    local IFS=,
    printf '%s' "${names[*]:--}"
}

while IFS=$'\t' read -r outcome carried elsewhere tool path session agent transcript; do
    if [[ -z $outcome || $outcome == \#* ]]; then
        continue
    fi
    transcript="${transcript%$'\r'}"
    path="${path%$'\r'}"
    case "$tool" in
        @age) age_state "$path" ;;
        @sessions) check "$path" "$(list_sessions)" 'session directories after pruning' ;;
        *)
            actual="$(describe_output "$(build_request "$tool" "$path" "$session" "$agent" "$transcript" | bash "$hook")")"
            check "$outcome"$'\t'"$carried"$'\t'"$elsewhere" "$actual" "$tool $path in $session/$agent"
            ;;
    esac
done < "$SCRIPT_DIR/guidance-gate-batch-cases.tsv"

# Calls racing for one file: exactly one carries it, and every other names it. Each file of a call is
# raced for on its own, so a path triggering one file keeps the count exact.
request="$(build_request Edit /repo/Cargo.toml race - plain)"
mkdir -p "$tmp_dir/race"
seq "$RACERS" | xargs -P "$RACERS" -I{} bash -c 'printf "%s" "$1" | bash "$2" > "$3/{}.out"' _ "$request" "$hook" "$tmp_dir/race"
carriers=0
namers=0
for result in "$tmp_dir/race"/*.out; do
    case "$(describe_output "$(cat -- "$result")")" in
        deny$'\t'languages/rust.md$'\t'-) carriers=$((carriers + 1)) ;;
        deny$'\t'-$'\t'languages/rust.md) namers=$((namers + 1)) ;;
    esac
done
check 1 "$carriers" 'of racing calls, one carries the file'
check "$((RACERS - 1))" "$namers" 'of racing calls, the rest name it'

printf '%s/%s passed\n' "$((total - failed))" "$total"
[[ $failed -eq 0 ]]
