#!/usr/bin/env bash
# Asserts session-start.sh against test/session-start-cases.tsv and the cases below.
# Run run-session-start-tests.ps1 for the .ps1 twin.
set -euo pipefail
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
TOP_DIR=$( git -C "$SCRIPT_DIR" rev-parse --show-toplevel )

source "$TOP_DIR/claude-code/hooks/session-start.sh"

FIXTURE_DIR="$(mktemp -d)"
trap 'rm -rf "$FIXTURE_DIR"' EXIT
mkdir -p "$FIXTURE_DIR/empty-bin"

# Makes an agent-dashboard whose governance subcommand prints `levels` and exits with a code, as does
# every other subcommand with no output, and prints the directory holding it.
build_dashboard_stub() {
    local exit_code="$1" bin="$FIXTURE_DIR/exit-$1-bin"
    mkdir -p "$bin"
    printf '#!/usr/bin/env bash\n[[ $1 != governance ]] || echo levels\nexit %s\n' "$exit_code" > "$bin/agent-dashboard"
    chmod +x "$bin/agent-dashboard"
    printf '%s' "$bin"
}

# The fixtures are in no dashboard project, whatever the host's own dashboard answers.
PATH="$(build_dashboard_stub 4):$PATH"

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

dash_to_empty() {
    [[ $1 == - ]] || printf '%s' "$1"
}

check_behind_case() {
    local deployed latest expected
    IFS=$'\t' read -r deployed latest expected <<< "$1"
    check "$expected" \
        "$(is_behind "$(dash_to_empty "$deployed")" "$(dash_to_empty "$latest")" && echo 1 || echo 0)" \
        "behind deployed=$deployed latest=$latest"
}

check_update_case() {
    local deployed latest failure expected
    IFS=$'\t' read -r deployed latest failure expected <<< "$1"
    check "$expected" "$(calc_update_message "$deployed" "$latest" "$(dash_to_empty "$failure")")" \
        "update failure=$failure"
}

# Builds a repo root holding the files a context case lists, and prints its path.
build_context_fixture() {
    local files="$1" root="$FIXTURE_DIR/$1"
    mkdir -p "$root"
    if [[ $files == *memory* ]]; then
        mkdir -p "$root/.agent"
        printf 'memory\n' > "$root/.agent/AGENTS.md"
    fi
    if [[ $files == *index* ]]; then
        mkdir -p "$root/.agent/doc"
        printf 'index\n' > "$root/.agent/doc/index.md"
    fi
    if [[ $files == *governance* ]]; then
        mkdir -p "$root/doc/maintainer"
        printf 'governance\n' > "$root/doc/maintainer/governance.md"
    fi
    if [[ $files == *personal* ]]; then
        mkdir -p "$root/.agent"
        printf 'personal\n' > "$root/.agent/governance.md"
    fi
    printf '%s' "$root"
}

check_context_case() {
    local exit_code files expected root path="$FIXTURE_DIR/empty-bin"
    IFS=$'\t' read -r exit_code files expected <<< "$1"
    root="$(build_context_fixture "$files")"
    [[ $exit_code == 127 ]] || path="$(build_dashboard_stub "$exit_code"):$PATH"
    expected="$(dash_to_empty "$expected")"
    expected="${expected//'\n'/$'\n'}"
    expected="${expected//'<memory>'/$root/.agent/AGENTS.md}"
    expected="${expected//'<index>'/$root/.agent/doc/index.md}"
    expected="${expected//'<governance>'/$root/doc/maintainer/governance.md}"
    expected="${expected//'<personal>'/$root/.agent/governance.md}"
    check "$expected" "$(PATH="$path" fetch_own_sections "$root" | join_sections)" "context exit=$exit_code files=$files"
}

# Joins the NUL-terminated sections on stdin with a blank line.
join_sections() {
    local section joined=''
    while IFS= read -r -d '' section; do
        joined+="${joined:+$'\n\n'}$section"
    done
    printf '%s' "$joined"
}

check_guidance_case() {
    local paths expected
    IFS=$'\t' read -r paths expected <<< "$1"
    paths="$(dash_to_empty "$paths")"
    check "$expected" "$(find_repo_guidance "${paths//,/$'\n'}" | paste -sd, - | grep . || echo -)" "guidance paths=$paths"
}

# Prints section N of a part case: its length in the Nth letter of the alphabet.
build_part_section() {
    local number="$1" len="$2" letters=abcdefghijklmnopqrstuvwxyz
    printf "%${len}s" '' | tr ' ' "${letters:number-1:1}"
}

check_part_case() {
    local wanted lens expected len number expected_text='' section
    local -a sections=() lengths=()
    IFS=$'\t' read -r wanted lens expected <<< "$1"
    [[ $lens == - ]] || IFS=, read -ra lengths <<< "$lens"
    for len in "${lengths[@]}"; do
        sections+=("$(build_part_section $((${#sections[@]} + 1)) "$len")")
    done
    if [[ $expected != - ]]; then
        for number in ${expected//,/ }; do
            section="$(build_part_section "$number" "${lengths[number - 1]}")"
            expected_text+="${expected_text:+$'\n\n'}$section"
        done
    fi
    check "$expected_text" "$(calc_context_part "$wanted" "${sections[@]}")" "part $wanted of $lens"
}

# Prints the body a chunk case's line lengths describe.
build_chunk_body() {
    local item count len number=0 line letters=abcdefghijklmnopqrstuvwxyz
    local -a lines=()
    for item in ${1//,/ }; do
        count=1
        len="$item"
        if [[ $item == *x* ]]; then
            count="${item%x*}"
            len="${item#*x}"
        fi
        for ((; count > 0; count--)); do
            printf -v line "%${len}s" ''
            lines+=("${line// /${letters:number % 26:1}}")
            number=$((number + 1))
        done
    done
    local IFS=$'\n'
    printf '%s' "${lines[*]}"
}

check_chunk_case() {
    local spec expected body section chunk header ranges='' bodies='' oversized=0
    IFS=$'\t' read -r spec expected <<< "$1"
    body="$(build_chunk_body "$spec")"
    section="Section:"$'\n\n'"$body"
    while IFS= read -r -d '' chunk; do
        (( ${#chunk} < 10000 )) || oversized=1
        bodies+="${chunk#*:$'\n\n'}"
        if [[ $chunk == "$section" ]]; then
            ranges+="${ranges:+,}-"
            continue
        fi
        header="${chunk%%:$'\n\n'*}"
        header="${header#Section, lines }"
        ranges+="${ranges:+,}${header%% of *}"
    done < <(calc_section_chunks "$section")
    check "$expected" "$ranges" "chunk ranges of $spec"
    check 0 "$oversized" "chunks of $spec stay under the cap"
    check "${body//$'\n'/}" "${bodies//$'\n'/}" "chunks of $spec hold the body whole"
}

while IFS=$'\t' read -r kind fields; do
    if [[ -z $kind || $kind == \#* ]]; then
        continue
    fi

    case $kind in
        behind) check_behind_case "$fields" ;;
        update) check_update_case "$fields" ;;
        context) check_context_case "$fields" ;;
        guidance) check_guidance_case "$fields" ;;
        part) check_part_case "$fields" ;;
        chunk) check_chunk_case "$fields" ;;
        *) echo "Error: unknown case kind '$kind'" >&2; exit 1 ;;
    esac
done < "$SCRIPT_DIR/session-start-cases.tsv"

# The ceiling keeps the fixture's non-repo directories from finding a repo above the temp dir.
export GIT_CEILING_DIRECTORIES="$FIXTURE_DIR"
repo="$FIXTURE_DIR/repo"
plain="$FIXTURE_DIR/plain"
git init -q "$repo"
mkdir -p "$repo/sub/deeper" "$plain"
check 1 "$([[ -d $(resolve_repo_root "$repo/sub/deeper")/.git ]] && echo 1 || echo 0)" 'a subdirectory of a repo resolves to the root holding .git'
check "$plain" "$(resolve_repo_root "$plain")" 'a directory outside any repo resolves to itself'

# The hook end to end: UTF-8 JSON on stdin, its additional context on stdout.
run_context_part() {
    printf '%s' "$1" | bash "$TOP_DIR/claude-code/hooks/session-start.sh" --context-part "$2" |
        jq -r '.hookSpecificOutput.additionalContext // empty' | tr -d '\r'
}
starts_with_section() {
    [[ $1 == "$2" || $1 == "$2"$'\n\n'* ]] && echo 1 || echo 0
}
dir="$plain/caf"$'\xc3\xa9'
mkdir -p "$dir/.agent"
printf 'memory caf\xc3\xa9\n' > "$dir/.agent/AGENTS.md"
check 1 "$(starts_with_section "$(run_context_part "{\"source\":\"clear\",\"cwd\":\"$dir\"}" 1)" \
    "Contents of $dir/.agent/AGENTS.md (project memory):"$'\n\n'"memory caf"$'\xc3\xa9')" \
    'a non-ASCII directory and project memory pass through end to end'
check '' "$(printf '{"source":"clear","cwd":"%s"}' "$dir" | bash "$TOP_DIR/claude-code/hooks/session-start.sh")" \
    'the run without a part loads no context'

# A non-ASCII repo root, which the .ps1 twin has to read from git output intact.
accented_repo="$FIXTURE_DIR/repo-caf"$'\xc3\xa9'
git init -q "$accented_repo"
mkdir -p "$accented_repo/.agent" "$accented_repo/sub"
printf 'memory caf\xc3\xa9\n' > "$accented_repo/.agent/AGENTS.md"
context="$(run_context_part "{\"source\":\"clear\",\"cwd\":\"$accented_repo/sub\"}" 1)"
check 1 "$(starts_with_section "$context" "Contents of $accented_repo/.agent/AGENTS.md (project memory):"$'\n\n'"memory caf"$'\xc3\xa9')" \
    'a subdirectory of a non-ASCII repo loads the root project memory end to end'

# The dashboard's governance comes whole from `agent-dashboard governance`, run in the repo root.
stub_bin="$FIXTURE_DIR/stub-bin"
mkdir -p "$stub_bin"
printf '#!/usr/bin/env bash\n[[ $1 == governance ]] || exit 2\nprintf "| Domain | Level | Set by |\\n| %%s |\\n" "$(basename "$PWD")"\n' \
    > "$stub_bin/agent-dashboard"
chmod +x "$stub_bin/agent-dashboard"
check "Output of agent-dashboard governance ($EFFECTIVE_GOVERNANCE_LABEL):"$'\n\n'"| Domain | Level | Set by |"$'\n'"| plain |" \
    "$(PATH="$stub_bin:$PATH" fetch_personal_governance_section "$plain")" 'the governance table is labeled and read from the repo root'

# The project settings follow the governance table end to end where `agent-dashboard settings`
# prints any, and add nothing where it prints nothing, as for a project with neither copy.
settings_repo="$FIXTURE_DIR/settings-repo"
git init -q "$settings_repo"
printf '#!/usr/bin/env bash\ncase $1 in\n  governance) echo "| Domain |" ;;\n  settings) [[ -f .agent/settings.md ]] && printf "## Validation (personal)\\n- fac test\\n" ;;\nesac\nexit 0\n' \
    > "$stub_bin/agent-dashboard"
context="$(PATH="$stub_bin:$PATH" run_context_part "{\"source\":\"startup\",\"cwd\":\"$settings_repo\"}" 1)"
check "Output of agent-dashboard governance ($EFFECTIVE_GOVERNANCE_LABEL):"$'\n\n'"| Domain |" \
    "$context" 'a project with no settings adds none to the context'
mkdir -p "$settings_repo/.agent"
: > "$settings_repo/.agent/settings.md"
context="$(PATH="$stub_bin:$PATH" run_context_part "{\"source\":\"startup\",\"cwd\":\"$settings_repo\"}" 1)"
check 1 "$(starts_with_section "$context" "Output of agent-dashboard governance ($EFFECTIVE_GOVERNANCE_LABEL):"$'\n\n'"| Domain |"$'\n\n'"Output of agent-dashboard settings ($PROJECT_SETTINGS_LABEL):"$'\n\n'"## Validation (personal)"$'\n'"- fac test")" \
    'the project settings follow the governance table'

# Prints the context every part settings.json runs loads for a request, one part per line, and fails
# where a part reaches the cap.
mapfile -t configured_parts < <(jq -r '.hooks.SessionStart[].hooks[].command
    | select(startswith("{{HOOK:session-start}} --context-part ")) | ltrimstr("{{HOOK:session-start}} --context-part ")' \
    "$TOP_DIR/claude-code/settings.json")
run_every_context_part() {
    local part context
    for part in "${configured_parts[@]}"; do
        context="$(run_context_part "$1" "$part")"
        (( ${#context} < 10000 )) || return 1
        printf '%s\n' "$context"
    done
}
# Prints the sections a context loads, one per line, as each file's path relative to the repo root or
# the Claude home, or the agent-dashboard command.
list_loaded_sections() {
    local line
    while IFS= read -r line; do
        line="${line%% (*}"
        line="${line#Output of }"
        line="${line#Contents of }"
        line="${line#"$2"/}"
        printf '%s\n' "${line#"$CLAUDE_HOME"/}"
    done < <(grep -E '^(Contents|Output) of ' <<<"$1")
}
list_sorted() {
    LC_ALL=C sort | paste -sd, -
}

# A main session gets each guidance file its repo's paths trigger once, across parts that each stay
# under the cap. A subagent's compaction and a resumed session get none.
guided="$plain/guided"
mkdir -p "$guided/.agent"
: > "$guided/install.sh"
oversized=0
context="$(run_every_context_part "{\"source\":\"startup\",\"cwd\":\"$guided\"}")" || oversized=1
check 0 "$oversized" 'every part stays under the cap'
check 'languages/bash.md,languages/common.md,practices/agent-dir.md,practices/debugging.md,practices/failures.md,practices/testing.md' \
    "$(list_loaded_sections "$context" "$guided" | list_sorted)" 'a main session loads what its repo triggers, each file once'
check 'languages/common.md' \
    "$(list_loaded_sections "$(run_context_part "{\"source\":\"compact\",\"cwd\":\"$guided\"}" 1)" "$guided" | head -n 1)" 'a compacted main session loads its guidance again'
check '' "$(run_context_part "{\"source\":\"compact\",\"cwd\":\"$guided\",\"agent_id\":\"a1\"}" 1)" 'a compacted subagent loads no guidance'
check '' "$(run_context_part "{\"source\":\"resume\",\"cwd\":\"$guided\"}" 1)" 'a resumed session loads nothing'

# guidance-gate matches absolute paths, so a scratch clone's own location triggers guidance too.
cloned="$plain/.agent/git/cloned"
git init -q "$cloned"
check 'practices/agent-dir.md,practices/scratch-clones.md' \
    "$(list_loaded_sections "$(run_every_context_part "{\"source\":\"startup\",\"cwd\":\"$cloned\"}")" "$cloned" | list_sorted)" \
    'a scratch clone loads what its location triggers'

# An agent edits the untracked scripts, but not their data or what is in scratch.
scripted="$plain/scripted"
mkdir -p "$scripted/.agent/scripts/data/tool" "$scripted/.agent/scratch"
: > "$scripted/.agent/scripts/tool.py"
: > "$scripted/.agent/scripts/data/tool/input.rs"
: > "$scripted/.agent/scratch/draft.c"
check 'languages/common.md,languages/python.md,practices/agent-dir.md,practices/debugging.md,practices/failures.md,practices/testing.md' \
    "$(list_loaded_sections "$(run_every_context_part "{\"source\":\"startup\",\"cwd\":\"$scripted\"}")" "$scripted" | list_sorted)" \
    'a main session loads what its .agent scripts trigger'

check 1 "$(bash "$TOP_DIR/claude-code/hooks/session-start.sh" --context-part 0 </dev/null 2>/dev/null && echo 0 || echo 1)" 'part 0 is rejected'
check 1 "$(bash "$TOP_DIR/claude-code/hooks/session-start.sh" --part 1 </dev/null 2>/dev/null && echo 0 || echo 1)" 'an unknown argument is rejected'

# A repo's own sections each arrive once, an oversized doc index as chunks of its lines, the last one
# filling part 1's room. They lead every part, so a subagent's part, which holds no guidance, starts
# its main session's part of the same number.
ordered="$plain/ordered"
mkdir -p "$ordered/.agent/doc" "$ordered/doc/maintainer"
printf 'memory\n' > "$ordered/.agent/AGENTS.md"
build_chunk_body 250x99 > "$ordered/.agent/doc/index.md"
printf 'governance\n' > "$ordered/doc/maintainer/governance.md"
printf 'personal\n' > "$ordered/.agent/governance.md"
: > "$ordered/install.sh"
main_request="{\"source\":\"startup\",\"cwd\":\"$ordered\"}"
subagent_request="{\"source\":\"compact\",\"cwd\":\"$ordered\",\"agent_id\":\"a1\"}"
oversized=0
subagent_context="$(PATH="$stub_bin:$PATH" run_every_context_part "$subagent_request")" || oversized=1
check 0 "$oversized" 'every part of a subagent with an oversized doc index stays under the cap'
check '.agent/AGENTS.md,.agent/doc/index.md,doc/maintainer/governance.md,agent-dashboard governance,.agent/doc/index.md,.agent/doc/index.md' \
    "$(list_loaded_sections "$subagent_context" "$ordered" | paste -sd, -)" 'a subagent loads its repo own sections, in order within each part'
oversized=0
main_context="$(PATH="$stub_bin:$PATH" run_every_context_part "$main_request")" || oversized=1
check 0 "$oversized" 'every part of a main session with an oversized doc index stays under the cap'
check '.agent/AGENTS.md,.agent/doc/index.md,.agent/doc/index.md,.agent/doc/index.md,agent-dashboard governance,doc/maintainer/governance.md,languages/bash.md,languages/common.md,practices/agent-dir.md,practices/debugging.md,practices/failures.md,practices/testing.md' \
    "$(list_loaded_sections "$main_context" "$ordered" | list_sorted)" 'a main session loads its own sections and guidance, each once'
leads=1
for part in "${configured_parts[@]}"; do
    subagent_part="$(PATH="$stub_bin:$PATH" run_context_part "$subagent_request" "$part")"
    [[ -z $subagent_part ]] && continue
    [[ $(starts_with_section "$(PATH="$stub_bin:$PATH" run_context_part "$main_request" "$part")" "$subagent_part") == 1 ]] || leads=0
done
check 1 "$leads" 'the own sections lead each part'

# settings.json runs one context part per number from 1, as many as every guidance file fills after
# three near-full parts of a repo's own sections, 1.5 times the 18.7 KB agent-dashboard has.
mapfile -t all_guidance < <(grep -v '^#' "$TRIGGER_TABLE" | cut -f4 | tr -d '\r' | tr ',' '\n' | grep . | awk '!seen[$0]++')
own_section="$(printf '%9000s' '')"
all_sections=("$own_section" "$own_section" "$own_section")
for relative in "${all_guidance[@]}"; do
    all_sections+=("$(fetch_file_section "$CLAUDE_HOME/$relative" "$GUIDANCE_LABEL")")
done
needed=0
packed=0
while context="$(calc_context_part $((needed + 1)) "${all_sections[@]}")" && [[ -n $context ]]; do
    needed=$((needed + 1))
    packed=$((packed + $(grep -c '^Contents of ' <<<"$context" || true)))
done
check "${#all_guidance[@]}" "$packed" 'every guidance file fits a part of its own'
check "$(seq -s, 1 "$needed")" "$(IFS=,; printf '%s' "${configured_parts[*]}")" \
    'settings.json runs each context part every guidance file fills after three of own sections'

# The update reports its last error line, or its exit status when it printed none.
UPDATE_SCRIPT="$FIXTURE_DIR/update-config.sh"
printf 'echo progress\nexit 0\n' > "$UPDATE_SCRIPT"
check '' "$(try_update_config fedcba9876543210fedcba9876543210fedcba98)" 'a successful update reports no failure'
printf 'echo "Warning: first" >&2\necho "Error: could not download x" >&2\nexit 1\n' > "$UPDATE_SCRIPT"
check 'could not download x' "$(try_update_config fedcba9876543210fedcba9876543210fedcba98)" 'a failed update reports its last error line'
printf 'exit 3\n' > "$UPDATE_SCRIPT"
check 'update-config.sh exited 3' "$(try_update_config fedcba9876543210fedcba9876543210fedcba98)" 'a silent failed update reports its exit status'

for source in startup clear compact; do
    check 1 "$([[ $source =~ $CONTEXT_SOURCES ]] && echo 1 || echo 0)" "context loads on $source"
done
check 0 "$([[ resume =~ $CONTEXT_SOURCES ]] && echo 1 || echo 0)" 'context skips resume'
check 1 "$([[ startup =~ $DRIFT_SOURCES ]] && echo 1 || echo 0)" 'drift checks on startup'
for source in resume clear compact; do
    check 0 "$([[ $source =~ $DRIFT_SOURCES ]] && echo 1 || echo 0)" "drift skips $source"
done

check 'claude-code' "$(calc_session_title 'C:\Git\claude-code' '')" 'title from a Windows path'
check 'claude-code' "$(calc_session_title '/home/me/claude-code/' '')" 'title from a path with a trailing slash'
check '' "$(calc_session_title '/home/me/claude-code' 'my name')" 'title keeps an existing custom title'
for source in startup resume fork; do
    check 1 "$([[ $source =~ $TITLE_SOURCES ]] && echo 1 || echo 0)" "title sets on $source"
done
for source in clear compact; do
    check 0 "$([[ $source =~ $TITLE_SOURCES ]] && echo 1 || echo 0)" "title skips $source"
done

printf '%s/%s passed\n' "$((total - failed))" "$total"
[[ $failed -eq 0 ]]
