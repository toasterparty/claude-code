#!/usr/bin/env bash
# Asserts status-line.sh against test/status-line-cases.tsv and the fixtures below, with a stub
# agent-dashboard first on PATH.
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

# The ceiling keeps the fixture's non-repo directory from finding a repo above the temp dir.
FIXTURE_DIR="$(mktemp -d)"
trap 'rm -rf "$FIXTURE_DIR"' EXIT
export GIT_CEILING_DIRECTORIES="$FIXTURE_DIR"
STUB_DIR="$FIXTURE_DIR/bin"
mkdir -p "$STUB_DIR" "$FIXTURE_DIR/empty-bin" "$FIXTURE_DIR/work"

# Makes the stub agent-dashboard print the line given, if any, and exit with the code given, writing
# an error line to stderr on a non-zero exit. It records its working directory in cwd.txt.
write_stub() {
    local exit_code="$1" line="$2"
    if [[ -n $line ]]; then printf '%s\n' "$line"; fi > "$STUB_DIR/stdout.txt"
    cat > "$STUB_DIR/agent-dashboard" <<EOF
#!/usr/bin/env bash
pwd > "$STUB_DIR/cwd.txt"
cat "$STUB_DIR/stdout.txt"
if [[ $exit_code != 0 ]]; then echo 'error: stub failure' >&2; fi
exit $exit_code
EOF
    chmod +x "$STUB_DIR/agent-dashboard"
}

while IFS=$'\t' read -r exit_code line expected; do
    if [[ -z $exit_code || $exit_code == \#* ]]; then
        continue
    fi

    write_stub "$exit_code" "$(dash_to_empty "$line")"
    check "$(dash_to_empty "$expected")" "$(PATH="$STUB_DIR:$PATH" fetch_counts_part "$FIXTURE_DIR/work")" \
        "agent-dashboard status exiting $exit_code with '$line'"
done < "$SCRIPT_DIR/status-line-cases.tsv"

check '' "$(PATH="$FIXTURE_DIR/empty-bin" fetch_counts_part "$FIXTURE_DIR/work")" 'no agent-dashboard on PATH shows no counts'

# The separator the user asked for: three em dashes (U+2014) between spaces, written as UTF-8 bytes.
SEPARATOR=$' \xe2\x80\x94\xe2\x80\x94\xe2\x80\x94 '

check 'Port the draw path' "$(calc_title_part 'fresh Port the draw path')" 'a fresh title shows as is'
check '' "$(calc_title_part 'stale Port the draw path')" 'a stale title is left out'
check '' "$(calc_title_part '')" 'no stored title shows nothing'
check "1 user action${SEPARATOR}Port the draw path" "$(join_status_parts '1 user action' 'Port the draw path')" 'the title follows the counts after three em dashes'
check 'Port the draw path' "$(join_status_parts '' 'Port the draw path')" 'a title without counts shows alone'
check '1 user action' "$(join_status_parts '1 user action' '')" 'counts without a title show alone'

# The status line end to end: Claude Code's status JSON on stdin, the line or nothing on stdout.
export PATH="$STUB_DIR:$PATH"
repo="$FIXTURE_DIR/repo"
git init -q "$repo"
mkdir -p "$repo/sub" "$FIXTURE_DIR/plain"

expect_line() {
    local expected="$1" request="$2" label="$3" actual status=0
    actual="$(printf '%s' "$request" | bash "$HOOK")" || status=$?
    ((status == 0)) || actual="exit $status"
    check "$expected" "$actual" "end to end: $label"
}

request_for() {
    jq -cn --arg dir "$1" '{cwd: $dir, workspace: {current_dir: $dir, project_dir: $dir}}'
}

counts='3 unblocked agent tasks | 1 blocked agent tasks | 2 user actions | 4 user decisions'
write_stub 0 "$counts"
expect_line "$counts" "$(request_for "$repo/sub")" 'the counts agent-dashboard prints show'
check "$repo/sub" "$(<"$STUB_DIR/cwd.txt")" 'end to end: agent-dashboard runs in the session directory'
expect_line "$counts" "$(request_for "$FIXTURE_DIR/plain")" 'a directory outside any repo still shows the counts'
expect_line '' '{"model":{"display_name":"Opus"}}' 'a request without a workspace shows nothing'

# The recommended commit title follows the counts. The first write lays out .agent/, which changes
# the working state, so the second records it as written.
printf 'one\n' > "$repo/notes.txt"
for _ in 1 2; do
    bash "$TOP_DIR/claude-code/practices/commit-title.sh" --repo "$repo" --title 'Port the draw path' > /dev/null
done
expect_line "$counts${SEPARATOR}Port the draw path" "$(request_for "$repo")" 'a fresh title follows the counts'
write_stub 3 ''
expect_line 'Port the draw path' "$(request_for "$repo")" 'a fresh title shows alone where agent-dashboard fails'
write_stub 0 "$counts"
rm "$repo/notes.txt"
expect_line "$counts" "$(request_for "$repo")" 'a stale title on a clean tree is left out'
printf 'two\n' > "$repo/notes.txt"
expect_line "$counts" "$(request_for "$repo")" 'a stale title on a dirty tree is left out'
rm "$repo/notes.txt" "$repo/.agent/commit-title.txt"
write_stub 4 ''
expect_line '' "$(request_for "$repo")" 'no counts and no title show nothing'
write_stub 0 "$counts"

# A non-ASCII repo root, which the .ps1 twin has to read from git output intact.
accented_repo="$FIXTURE_DIR/repo-caf"$'\xc3\xa9'
git init -q "$accented_repo"
mkdir -p "$accented_repo/sub"
printf 'one\n' > "$accented_repo/notes.txt"
for _ in 1 2; do
    bash "$TOP_DIR/claude-code/practices/commit-title.sh" --repo "$accented_repo" --title 'Port the draw path' > /dev/null
done
expect_line "$counts${SEPARATOR}Port the draw path" \
    "$(request_for "$accented_repo/sub")" 'a subdirectory of a non-ASCII repo shows the title of its root'

# The 5-hour usage the session reserve reads, cached in the Claude home the status line runs from.
home="$FIXTURE_DIR/home"
mkdir -p "$home/hooks"
cp "$HOOK" "$TOP_DIR/claude-code/hooks/session-reserve.sh" "$home/hooks/"
usage_request="$(jq -cn --arg dir "$FIXTURE_DIR/plain" '{workspace: {current_dir: $dir},
    rate_limits: {five_hour: {used_percentage: 23.5, resets_at: 1738425600}, seven_day: {used_percentage: 41.2, resets_at: 1738857600}}}')"
before="$(date +%s)"
check "$counts" \
    "$(printf '%s' "$usage_request" | bash "$home/hooks/status-line.sh")" 'usage: a request with rate limits still shows the counts'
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
printf '%s' "$(request_for "$FIXTURE_DIR/plain")" | bash "$home/hooks/status-line.sh" > /dev/null
check '1 50 2' "$(cat "$home/session-reserve/usage")" 'usage: a request without rate limits leaves the cache alone'

printf '%s/%s passed\n' "$((total - failed))" "$total"
[[ $failed -eq 0 ]]
