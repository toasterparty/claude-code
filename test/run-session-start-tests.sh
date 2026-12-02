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

check_drift_case() {
    local deployed latest expected
    IFS=$'\t' read -r deployed latest expected <<< "$1"
    check "$(dash_to_empty "$expected")" \
        "$(calc_drift_message "$(dash_to_empty "$deployed")" "$(dash_to_empty "$latest")")" \
        "deployed=$deployed latest=$latest"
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
        drift) check_drift_case "$fields" ;;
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
