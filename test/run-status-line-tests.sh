#!/usr/bin/env bash
# Asserts status-line.sh end to end: Claude Code's status JSON on stdin, the line or nothing on stdout.
# Which title is suggested is run-commit-title-tests.sh's to assert.
# Run run-status-line-tests.ps1 for the .ps1 twin, which must pass the same cases.
set -euo pipefail
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
TOP_DIR=$( git -C "$SCRIPT_DIR" rev-parse --show-toplevel )
HOOK="$TOP_DIR/claude-code/hooks/status-line.sh"
COMMIT_TITLE="$TOP_DIR/claude-code/practices/commit-title.sh"

total=0
failed=0

# The ceiling keeps the fixture's non-repo directory from finding a repo above the temp dir.
fixture_dir="$(mktemp -d)"
trap 'rm -rf "$fixture_dir"' EXIT
export GIT_CEILING_DIRECTORIES="$fixture_dir"

expect_line() {
    local expected="$1" request="$2" label="$3" actual status=0
    actual="$(printf '%s' "$request" | bash "$HOOK")" || status=$?
    ((status == 0)) || actual="exit $status"
    total=$((total + 1))
    if [[ $actual != "$expected" ]]; then
        failed=$((failed + 1))
        printf 'FAIL expected=%s actual=%s : %s\n' "$expected" "$actual" "$label"
    fi
}

request_for() {
    jq -cn --arg dir "$1" '{cwd: $dir, workspace: {current_dir: $dir, project_dir: $dir}}'
}

# The accent is one the .ps1 twin has to carry intact through the console's code page.
repo="$fixture_dir/repo-caf"$'\xc3\xa9'
git init -q "$repo"
mkdir "$repo/sub" "$fixture_dir/plain"

expect_line '' "$(request_for "$repo")" 'a repo with no stored title shows nothing'
bash "$COMMIT_TITLE" --repo "$repo" --title 'Port the draw path'
expect_line 'Port the draw path' "$(request_for "$repo")" 'the suggested title shows'
expect_line 'Port the draw path' "$(request_for "$repo/sub")" 'a subdirectory shows the title of its repo'
expect_line '' "$(request_for "$fixture_dir/plain")" 'a directory outside any repo shows nothing'
expect_line '' "$(request_for "$fixture_dir/gone")" 'a directory since deleted shows nothing'
expect_line '' '{"model":{"display_name":"Opus"}}' 'a request without a workspace shows nothing'

printf '%s/%s passed\n' "$((total - failed))" "$total"
[[ $failed -eq 0 ]]
