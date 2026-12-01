#!/usr/bin/env bash
# Asserts claude-code/practices/agent-dir/ensure-layout.sh and clear-inbox.sh against throwaway
# directories.
set -euo pipefail
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
TOP_DIR=$( git -C "$SCRIPT_DIR" rev-parse --show-toplevel )
ENSURE_LAYOUT="$TOP_DIR/claude-code/practices/agent-dir/ensure-layout.sh"
CLEAR_INBOX="$TOP_DIR/claude-code/practices/agent-dir/clear-inbox.sh"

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

check_exit() {
    local expected="$1" label="$2" script="$3" actual=0
    shift 3
    bash "$script" "$@" >/dev/null 2>&1 || actual=$?
    check "$expected" "$actual" "${script##*/}: $label"
}

list_tree() {
    (cd "$1" && find . | LC_ALL=C sort)
}

FIXTURE_DIR="$(mktemp -d)"
trap 'rm -rf "$FIXTURE_DIR"' EXIT

fresh="$FIXTURE_DIR/fresh"
mkdir "$fresh"
check "created $fresh/.agent
created $fresh/.agent/.gitignore
created $fresh/.agent/inbox
created $fresh/.agent/outbox
created $fresh/.agent/reports
created $fresh/.agent/scripts
created $fresh/.agent/doc" "$(bash "$ENSURE_LAYOUT" --repo "$fresh")" 'a fresh repo gets every part, each printed'
check '*' "$(<"$fresh/.agent/.gitignore")" 'the created .gitignore ignores all of .agent'
check '.
./.agent
./.agent/.gitignore
./.agent/doc
./.agent/inbox
./.agent/outbox
./.agent/reports
./.agent/scripts' "$(list_tree "$fresh")" 'a fresh repo gets nothing beyond the layout'

before=$(list_tree "$fresh")
check '' "$(bash "$ENSURE_LAYOUT" --repo "$fresh")" 'a rerun prints nothing'
check "$before" "$(list_tree "$fresh")" 'a rerun changes no path'

custom="$FIXTURE_DIR/custom"
mkdir -p "$custom/.agent"
printf '*.log\n' > "$custom/.agent/.gitignore"
check "created $custom/.agent/inbox
created $custom/.agent/outbox
created $custom/.agent/reports
created $custom/.agent/scripts
created $custom/.agent/doc" "$(bash "$ENSURE_LAYOUT" --repo "$custom")" 'an existing .agent gets only the missing dirs'
check '*.log' "$(<"$custom/.agent/.gitignore")" 'an existing .gitignore with other content is left as it is'

partial="$FIXTURE_DIR/partial"
mkdir -p "$partial/.agent/inbox"
printf '*\n' > "$partial/.agent/.gitignore"
printf 'plan\n' > "$partial/.agent/inbox/plan.md"
bash "$ENSURE_LAYOUT" --repo "$partial" >/dev/null
check 'plan' "$(<"$partial/.agent/inbox/plan.md")" 'a file the user left in inbox is untouched'
check './plan.md' "$(cd "$partial/.agent/inbox" && find . -mindepth 1)" 'nothing is added inside an existing inbox'

check_exit 2 'a missing --repo is rejected' "$ENSURE_LAYOUT"
check_exit 2 'a --repo with no value is rejected' "$ENSURE_LAYOUT" --repo
check_exit 2 'a --repo that is not a directory is rejected' "$ENSURE_LAYOUT" --repo "$FIXTURE_DIR/absent"
check_exit 2 'an unknown argument is rejected' "$ENSURE_LAYOUT" --repo "$fresh" --bogus
check 'false' "$([[ -e "$FIXTURE_DIR/absent" ]] && echo true || echo false)" 'a rejected --repo creates nothing'

# clear-inbox.sh

# Prints a fresh repo whose inbox holds files, a nested file, and a directory, with a doc beside it
new_inbox_repo() {
    local repo
    repo=$(mktemp -d "$FIXTURE_DIR/inbox.XXXXXX")
    mkdir -p "$repo/.agent/inbox/data" "$repo/.agent/inbox/sub" "$repo/.agent/doc"
    printf 'plan\n' > "$repo/.agent/inbox/plan.md"
    printf 'notes\n' > "$repo/.agent/inbox/my notes.md"
    printf '1,2\n' > "$repo/.agent/inbox/data/run1.csv"
    printf 'keep\n' > "$repo/.agent/inbox/sub/keep.md"
    printf 'drop\n' > "$repo/.agent/inbox/sub/drop.md"
    printf 'doc\n' > "$repo/.agent/doc/kept.md"
    echo "$repo"
}

clear_repo=$(new_inbox_repo)
check 'deleted plan.md
deleted data
deleted my notes.md' "$(bash "$CLEAR_INBOX" --repo "$clear_repo" plan.md data 'my notes.md')" 'named files and a directory are deleted, each printed'
check '.
./sub
./sub/drop.md
./sub/keep.md' "$(list_tree "$clear_repo/.agent/inbox")" 'assets not named stay in the inbox'
bash "$CLEAR_INBOX" --repo "$clear_repo" sub/drop.md >/dev/null
check '.
./sub
./sub/keep.md' "$(list_tree "$clear_repo/.agent/inbox")" 'a nested name deletes only that file'

clear_repo=$(new_inbox_repo)
before=$(list_tree "$clear_repo")
check_exit 1 'a missing name is rejected' "$CLEAR_INBOX" --repo "$clear_repo" plan.md absent.md
check "$before" "$(list_tree "$clear_repo")" 'a missing name deletes nothing, not even the names before it'
check_exit 2 'a .. component is rejected' "$CLEAR_INBOX" --repo "$clear_repo" ../doc/kept.md
check_exit 2 'a . component is rejected' "$CLEAR_INBOX" --repo "$clear_repo" sub/.
check_exit 2 'the inbox itself is rejected' "$CLEAR_INBOX" --repo "$clear_repo" .
check_exit 2 'an absolute path is rejected' "$CLEAR_INBOX" --repo "$clear_repo" "$clear_repo/.agent/doc/kept.md"
check "$before" "$(list_tree "$clear_repo")" 'a rejected name deletes nothing'

check_exit 2 'a missing --repo is rejected' "$CLEAR_INBOX" plan.md
check_exit 2 'no name is rejected' "$CLEAR_INBOX" --repo "$clear_repo"
check_exit 2 'an empty name is rejected' "$CLEAR_INBOX" --repo "$clear_repo" ''
check_exit 2 'an unknown argument is rejected' "$CLEAR_INBOX" --repo "$clear_repo" --bogus plan.md
check_exit 1 'a repo without an inbox is rejected' "$CLEAR_INBOX" --repo "$fresh/.agent/doc" plan.md
check "$before" "$(list_tree "$clear_repo")" 'a rejected call deletes nothing'

# Git Bash on Windows copies instead of linking unless the account may create symlinks, but any
# account may create a junction, which Git Bash reads as a symlink
link_dir() {
    local target=$1 link=$2
    ln -s "$target" "$link" 2>/dev/null || true
    [[ ! -L "$link" ]] || return 0
    rm -rf "$link"
    command -v cygpath >/dev/null || return 0
    cmd //c mklink //J "$(cygpath -w "$link")" "$(cygpath -w "$target")" >/dev/null || true
}

clear_repo=$(new_inbox_repo)
outside="$FIXTURE_DIR/outside"
mkdir -p "$outside"
printf 'outside\n' > "$outside/kept.md"
link_dir "$outside" "$clear_repo/.agent/inbox/link-out"
if [[ -L "$clear_repo/.agent/inbox/link-out" ]]; then
    check_exit 2 'a symlink that points out of the inbox is rejected' "$CLEAR_INBOX" --repo "$clear_repo" link-out
    check_exit 2 'a name through a symlink that points out is rejected' "$CLEAR_INBOX" --repo "$clear_repo" link-out/kept.md
    check 'outside' "$(<"$outside/kept.md")" 'a symlink out deletes nothing outside the inbox'
else
    echo 'skipped 3 symlink checks: this account cannot create symlinks'
fi

printf '%s/%s passed\n' "$((total - failed))" "$total"
[[ $failed -eq 0 ]]
