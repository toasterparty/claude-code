#!/usr/bin/env bash
# Asserts status-line.sh against test/status-line-cases.tsv and the fixtures below.
# Run run-status-line-tests.ps1 for the .ps1 twin.
set -euo pipefail
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
TOP_DIR=$( git -C "$SCRIPT_DIR" rev-parse --show-toplevel )
HOOK="$TOP_DIR/claude-code/hooks/status-line.sh"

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

dash_to_empty() {
    [[ $1 == - ]] || printf '%s' "$1"
}

while IFS=$'\t' read -r agenda_line expected; do
    if [[ -z $agenda_line || $agenda_line == \#* ]]; then
        continue
    fi

    check "$(dash_to_empty "$expected")" "$(calc_status_line "$agenda_line")" \
        "an agenda holding only '$agenda_line'"
done < "$SCRIPT_DIR/status-line-cases.tsv"

check 'Port the draw path' "$(calc_title_part 'fresh Port the draw path' dirty)" 'a fresh title shows as is'
check '(stale) Port the draw path' "$(calc_title_part 'stale Port the draw path' dirty)" 'a stale title on a dirty tree is marked'
check '' "$(calc_title_part 'stale Port the draw path' clean)" 'a stale title on a clean tree is left out'
check '' "$(calc_title_part '' dirty)" 'no stored title shows nothing'
check '1 user action --- Port the draw path' "$(join_status_parts '1 user action' 'Port the draw path')" 'the title follows the counts'
check 'Port the draw path' "$(join_status_parts '' 'Port the draw path')" 'a title without counts shows alone'
check '1 user action' "$(join_status_parts '1 user action' '')" 'counts without a title show alone'

# The status line end to end: Claude Code's status JSON on stdin, the line or nothing on stdout.
# The ceiling keeps the fixture's non-repo directory from finding a repo above the temp dir.
FIXTURE_DIR="$(mktemp -d)"
trap 'rm -rf "$FIXTURE_DIR"' EXIT
export GIT_CEILING_DIRECTORIES="$FIXTURE_DIR"
repo="$FIXTURE_DIR/repo"
doc_dir="$repo/.agent/doc"
git init -q "$repo"
mkdir -p "$repo/sub" "$doc_dir" "$FIXTURE_DIR/plain"

expect_line() {
    local expected="$1" request="$2" label="$3" actual status=0
    actual="$(printf '%s' "$request" | bash "$HOOK")" || status=$?
    ((status == 0)) || actual="exit $status"
    check "$expected" "$actual" "end to end: $label"
}

request_for() {
    jq -cn --arg dir "$1" '{cwd: $dir, workspace: {current_dir: $dir, project_dir: $dir}}'
}

expect_line '' "$(request_for "$repo")" 'a repo without an agenda shows nothing'
printf '# Agenda\n\n## Hooks - 2026-11-25\n' > "$doc_dir/agenda.md"
expect_line '' "$(request_for "$repo")" 'an agenda without items shows nothing'
cat > "$doc_dir/agenda.md" <<'EOF'
# Agenda

## Hooks - 2026-11-25
- #1 Port the premultiplied draw path
- #2 Refine the status line twins
    - The sub-bullet `User Task` is context, not an item
- #3 Port the draw path to the pause screen `blocked by #4`
- #4 Decide whether the pause screen draws premultiplied `User Decision`
- #5 Decide the reticle color `User Decision` `open @8464ba4`
EOF
expect_line '2 unblocked agent tasks | 1 blocked agent task | 2 user decisions' \
    "$(request_for "$repo")" 'a count above 1 takes the plural noun, 1 the singular, and a kind with no item is left out'
expect_line '2 unblocked agent tasks | 1 blocked agent task | 2 user decisions' \
    "$(request_for "$repo/sub")" 'a subdirectory shows the counts of the repo root agenda'
# A split agenda keeps unsplit sections in index.md. The section file has CRLF line ends, which
# must not hide the tag that ends a line.
mkdir "$doc_dir/agenda"
mv "$doc_dir/agenda.md" "$doc_dir/agenda/index.md"
printf '# Board\r\n- #6 Flash the board `User Task`\r\n- #7 Flash the spare board `User Task`\r\n' \
    > "$doc_dir/agenda/board.md"
expect_line '2 unblocked agent tasks | 1 blocked agent task | 2 user actions | 2 user decisions' \
    "$(request_for "$repo")" 'a split agenda counts the items of the index and every section file'

# The recommended commit title follows the counts. The first write lays out .agent/, which changes
# the working state, so the second records it as written.
counts='2 unblocked agent tasks | 1 blocked agent task | 2 user actions | 2 user decisions'
printf 'one\n' > "$repo/notes.txt"
for _ in 1 2; do
    bash "$TOP_DIR/claude-code/practices/commit-title.sh" --repo "$repo" --title 'Port the draw path' > /dev/null
done
expect_line "$counts --- Port the draw path" "$(request_for "$repo")" 'a fresh title follows the counts'
rm "$repo/notes.txt"
expect_line "$counts" "$(request_for "$repo")" 'a stale title on a clean tree is left out'
printf 'two\n' > "$repo/notes.txt"
expect_line "$counts --- (stale) Port the draw path" "$(request_for "$repo")" 'a stale title on a dirty tree is marked'
rm "$repo/notes.txt" "$repo/.agent/commit-title.txt"

expect_line '' "$(request_for "$FIXTURE_DIR/plain")" 'a directory outside any repo shows nothing'
expect_line '' '{"model":{"display_name":"Opus"}}' 'a request without a workspace shows nothing'
# A non-ASCII repo root, which the .ps1 twin has to read from git output intact.
accented_repo="$FIXTURE_DIR/repo-caf"$'\xc3\xa9'
git init -q "$accented_repo"
mkdir -p "$accented_repo/sub" "$accented_repo/.agent/doc"
printf -- '- #1 Port the draw path\n' > "$accented_repo/.agent/doc/agenda.md"
expect_line '1 unblocked agent task' \
    "$(request_for "$accented_repo/sub")" 'a subdirectory of a non-ASCII repo shows the root agenda'

# The 5-hour usage the session reserve reads, cached in the Claude home the status line runs from.
home="$FIXTURE_DIR/home"
mkdir -p "$home/hooks"
cp "$HOOK" "$TOP_DIR/claude-code/hooks/session-reserve.sh" "$home/hooks/"
usage_request="$(jq -cn --arg dir "$repo" '{workspace: {current_dir: $dir},
    rate_limits: {five_hour: {used_percentage: 23.5, resets_at: 1738425600}, seven_day: {used_percentage: 41.2, resets_at: 1738857600}}}')"
before="$(date +%s)"
check '2 unblocked agent tasks | 1 blocked agent task | 2 user actions | 2 user decisions' \
    "$(printf '%s' "$usage_request" | bash "$home/hooks/status-line.sh")" 'usage: a request with rate limits still shows the agenda counts'
after="$(date +%s)"
read -r fetched_at cached_usage < "$home/session-reserve/usage"
check '23 1738425600' "$cached_usage" 'usage: the 5-hour window is cached, its percentage rounded down'
check 1 "$((fetched_at >= before && fetched_at <= after))" 'usage: the cache records when the status line wrote it'
echo '1 60 1738425600' > "$home/session-reserve/usage"
printf '%s' "$usage_request" | bash "$home/hooks/status-line.sh" > /dev/null
read -r fetched_at cached_usage < "$home/session-reserve/usage"
check '60 1738425600' "$cached_usage" 'usage: a lower reading in the cached window leaves the higher one'
check 1 "$((fetched_at >= before))" 'usage: a lower reading kept out still refreshes the cache time'
echo '1 50 2' > "$home/session-reserve/usage"
printf '%s' "$(request_for "$repo")" | bash "$home/hooks/status-line.sh" > /dev/null
check '1 50 2' "$(cat "$home/session-reserve/usage")" 'usage: a request without rate limits leaves the cache alone'

printf '%s/%s passed\n' "$((total - failed))" "$total"
[[ $failed -eq 0 ]]
