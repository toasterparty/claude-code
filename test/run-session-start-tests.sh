#!/usr/bin/env bash
# Asserts session-start.sh against test/session-start-cases.tsv and the cases below.
# Run run-session-start-tests.ps1 for the .ps1 twin.
set -euo pipefail
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
TOP_DIR=$( git -C "$SCRIPT_DIR" rev-parse --show-toplevel )

source "$TOP_DIR/claude-code/hooks/session-start.sh"

FIXTURE_DIR="$(mktemp -d)"
trap 'rm -rf "$FIXTURE_DIR"' EXIT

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
    local files expected root
    IFS=$'\t' read -r files expected <<< "$1"
    root="$(build_context_fixture "$files")"
    expected="$(dash_to_empty "$expected")"
    expected="${expected//'\n'/$'\n'}"
    expected="${expected//'<memory>'/$root/.agent/AGENTS.md}"
    expected="${expected//'<index>'/$root/.agent/doc/index.md}"
    expected="${expected//'<governance>'/$root/doc/maintainer/governance.md}"
    expected="${expected//'<personal>'/$root/.agent/governance.md}"
    check "$expected" "$(fetch_repo_context "$root")" "context files=$files"
}

while IFS=$'\t' read -r kind fields; do
    if [[ -z $kind || $kind == \#* ]]; then
        continue
    fi

    case $kind in
        behind) check_behind_case "$fields" ;;
        update) check_update_case "$fields" ;;
        context) check_context_case "$fields" ;;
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
dir="$plain/caf"$'\xc3\xa9'
mkdir -p "$dir/.agent"
printf 'memory caf\xc3\xa9\n' > "$dir/.agent/AGENTS.md"
check "Contents of $dir/.agent/AGENTS.md (project memory):"$'\n\n'"memory caf"$'\xc3\xa9' \
    "$(printf '{"source":"clear","cwd":"%s"}' "$dir" | bash "$TOP_DIR/claude-code/hooks/session-start.sh" |
        jq -r '.hookSpecificOutput.additionalContext' | tr -d '\r')" \
    'a non-ASCII directory and project memory pass through end to end'

# A non-ASCII repo root, which the .ps1 twin has to read from git output intact.
accented_repo="$FIXTURE_DIR/repo-caf"$'\xc3\xa9'
git init -q "$accented_repo"
mkdir -p "$accented_repo/.agent" "$accented_repo/sub"
printf 'memory caf\xc3\xa9\n' > "$accented_repo/.agent/AGENTS.md"
context="$(printf '{"source":"clear","cwd":"%s"}' "$accented_repo/sub" | bash "$TOP_DIR/claude-code/hooks/session-start.sh" |
    jq -r '.hookSpecificOutput.additionalContext' | tr -d '\r')"
check 1 "$([[ $context == *$'\n\n'"memory caf"$'\xc3\xa9' ]] && echo 1 || echo 0)" 'a subdirectory of a non-ASCII repo loads the root project memory end to end'

# The effective governance table follows the docs where `agent-dashboard governance` prints one,
# run from the repo root, and nothing else changes where the command is missing or fails.
stub_bin="$FIXTURE_DIR/stub-bin"
mkdir -p "$stub_bin" "$FIXTURE_DIR/empty-bin"
printf '#!/usr/bin/env bash\n[[ $1 == governance ]] || exit 2\nprintf "| Domain | Level | Set by |\\n| %%s |\\n" "$(basename "$PWD")"\n' \
    > "$stub_bin/agent-dashboard"
chmod +x "$stub_bin/agent-dashboard"
check "Output of agent-dashboard governance ($EFFECTIVE_GOVERNANCE_LABEL):"$'\n\n'"| Domain | Level | Set by |"$'\n'"| plain |" \
    "$(PATH="$stub_bin:$PATH" fetch_command_section "$plain" governance "$EFFECTIVE_GOVERNANCE_LABEL")" 'the governance table is labeled and read from the repo root'
check '' "$(PATH="$FIXTURE_DIR/empty-bin" fetch_command_section "$plain" governance "$EFFECTIVE_GOVERNANCE_LABEL")" 'no agent-dashboard command adds no table'
printf '#!/usr/bin/env bash\necho "error: unreachable" >&2\nexit 1\n' > "$stub_bin/agent-dashboard"
check '' "$(PATH="$stub_bin:$PATH" fetch_command_section "$plain" governance "$EFFECTIVE_GOVERNANCE_LABEL")" 'a failing agent-dashboard command adds no table'

# The project settings follow the governance table end to end where `agent-dashboard settings`
# prints any, and add nothing where it prints nothing, as for a project with neither copy.
settings_repo="$FIXTURE_DIR/settings-repo"
git init -q "$settings_repo"
printf '#!/usr/bin/env bash\ncase $1 in\n  governance) echo "| Domain |" ;;\n  settings) [[ -f .agent/settings.md ]] && printf "## Validation (personal)\\n- fac test\\n" ;;\nesac\nexit 0\n' \
    > "$stub_bin/agent-dashboard"
context="$(printf '{"source":"startup","cwd":"%s"}' "$settings_repo" |
    PATH="$stub_bin:$PATH" bash "$TOP_DIR/claude-code/hooks/session-start.sh" | jq -r '.hookSpecificOutput.additionalContext')"
check "Output of agent-dashboard governance ($EFFECTIVE_GOVERNANCE_LABEL):"$'\n\n'"| Domain |" \
    "$context" 'a project with no settings adds none to the context'
mkdir -p "$settings_repo/.agent"
: > "$settings_repo/.agent/settings.md"
context="$(printf '{"source":"startup","cwd":"%s"}' "$settings_repo" |
    PATH="$stub_bin:$PATH" bash "$TOP_DIR/claude-code/hooks/session-start.sh" | jq -r '.hookSpecificOutput.additionalContext')"
check "Output of agent-dashboard governance ($EFFECTIVE_GOVERNANCE_LABEL):"$'\n\n'"| Domain |"$'\n\n'"Output of agent-dashboard settings ($PROJECT_SETTINGS_LABEL):"$'\n\n'"## Validation (personal)"$'\n'"- fac test" \
    "$context" 'the project settings follow the governance table'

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
