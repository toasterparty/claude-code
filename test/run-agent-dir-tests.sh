#!/usr/bin/env bash
# Asserts claude-code/practices/agent-dir/ensure-layout.sh, clear-inbox.sh, and archive-inbox.sh
# against throwaway directories.
set -euo pipefail
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
TOP_DIR=$( git -C "$SCRIPT_DIR" rev-parse --show-toplevel )
ENSURE_LAYOUT="$TOP_DIR/claude-code/practices/agent-dir/ensure-layout.sh"
CLEAR_INBOX="$TOP_DIR/claude-code/practices/agent-dir/clear-inbox.sh"
ARCHIVE_INBOX="$TOP_DIR/claude-code/practices/agent-dir/archive-inbox.sh"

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
created $fresh/.agent/scripts
created $fresh/.agent/doc" "$(bash "$ENSURE_LAYOUT" --repo "$fresh")" 'a fresh repo gets every part, each printed'
check '*' "$(<"$fresh/.agent/.gitignore")" 'the created .gitignore ignores all of .agent'
check '.
./.agent
./.agent/.gitignore
./.agent/doc
./.agent/inbox
./.agent/outbox
./.agent/scripts' "$(list_tree "$fresh")" 'a fresh repo gets nothing beyond the layout, report drafts included'

before=$(list_tree "$fresh")
check '' "$(bash "$ENSURE_LAYOUT" --repo "$fresh")" 'a rerun prints nothing'
check "$before" "$(list_tree "$fresh")" 'a rerun changes no path'

custom="$FIXTURE_DIR/custom"
mkdir -p "$custom/.agent"
printf '*.log\n' > "$custom/.agent/.gitignore"
check "created $custom/.agent/inbox
created $custom/.agent/outbox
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

# archive-inbox.sh

archive_repo=$(new_inbox_repo)
check 'archived plan.md to .agent/doc/_archive/plan.md
archived data to .agent/doc/_archive/data
archived my notes.md to .agent/doc/_archive/my notes.md
archived sub/drop.md to .agent/doc/_archive/sub/drop.md' "$(bash "$ARCHIVE_INBOX" --repo "$archive_repo" plan.md data/ 'my notes.md' sub/drop.md)" 'named files, a directory, and a nested file are archived, each printed'
check '.
./sub
./sub/keep.md' "$(list_tree "$archive_repo/.agent/inbox")" 'assets not named stay in the inbox'
check '.
./_archive
./_archive/data
./_archive/data/run1.csv
./_archive/my notes.md
./_archive/plan.md
./_archive/sub
./_archive/sub/drop.md
./kept.md' "$(list_tree "$archive_repo/.agent/doc")" 'archived assets land under doc/_archive with their inbox paths'
check '1,2' "$(<"$archive_repo/.agent/doc/_archive/data/run1.csv")" 'an archived directory keeps its contents'

printf 'plan v2\n' > "$archive_repo/.agent/inbox/plan.md"
mkdir "$archive_repo/.agent/inbox/data"
check 'archived plan.md to .agent/doc/_archive/plan-2.md
archived data to .agent/doc/_archive/data-2' "$(bash "$ARCHIVE_INBOX" --repo "$archive_repo" plan.md data)" 'a taken archive name gets a numeric suffix'
check 'plan' "$(<"$archive_repo/.agent/doc/_archive/plan.md")" 'an earlier archive entry is never overwritten'
printf 'plan v3\n' > "$archive_repo/.agent/inbox/plan.md"
check 'archived plan.md to .agent/doc/_archive/plan-3.md' "$(bash "$ARCHIVE_INBOX" --repo "$archive_repo" plan.md)" 'the suffix counts past every taken one'
check 'archived sub to .agent/doc/_archive/sub-2
skipped sub/keep.md: an earlier name in this call moved it' "$(bash "$ARCHIVE_INBOX" --repo "$archive_repo" sub sub/keep.md)" 'a name inside an earlier name in the call is skipped'

archive_repo=$(new_inbox_repo)
before=$(list_tree "$archive_repo")
check_exit 1 'a missing name is rejected' "$ARCHIVE_INBOX" --repo "$archive_repo" plan.md absent.md
check_exit 2 'a .. component is rejected' "$ARCHIVE_INBOX" --repo "$archive_repo" ../doc/kept.md
check_exit 2 'the inbox itself is rejected' "$ARCHIVE_INBOX" --repo "$archive_repo" .
check_exit 2 'an absolute path is rejected' "$ARCHIVE_INBOX" --repo "$archive_repo" "$archive_repo/.agent/doc/kept.md"
check_exit 2 'a missing --repo is rejected' "$ARCHIVE_INBOX" plan.md
check_exit 2 'no name is rejected' "$ARCHIVE_INBOX" --repo "$archive_repo"
check_exit 2 'an unknown argument is rejected' "$ARCHIVE_INBOX" --repo "$archive_repo" --bogus plan.md
check_exit 1 'a repo without an inbox is rejected' "$ARCHIVE_INBOX" --repo "$fresh/.agent/doc" plan.md
check "$before" "$(list_tree "$archive_repo")" 'a rejected call moves nothing, not even the names before a bad one'

# The repo path an agent passes may be in any form Git Bash accepts
if command -v cygpath >/dev/null; then
    archive_repo=$(new_inbox_repo)
    check 'archived plan.md to .agent/doc/_archive/plan.md' "$(bash "$ARCHIVE_INBOX" --repo "$(cygpath -m "$archive_repo")" plan.md)" 'a C:/ repo path is accepted'
    check 'archived data to .agent/doc/_archive/data' "$(bash "$ARCHIVE_INBOX" --repo "$(cygpath -w "$archive_repo")" data)" 'a C:\ repo path is accepted'
    check 'deleted my notes.md' "$(bash "$CLEAR_INBOX" --repo "$(cygpath -w "$archive_repo")" 'my notes.md')" 'clear-inbox accepts a C:\ repo path'
fi
archive_repo=$(new_inbox_repo)
check 'archived plan.md to .agent/doc/_archive/plan.md' "$(cd "$archive_repo/.agent" && bash "$ARCHIVE_INBOX" --repo .. plan.md)" 'a relative repo path is accepted'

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
    check_exit 2 'a symlink that points out of the inbox is not archived' "$ARCHIVE_INBOX" --repo "$clear_repo" link-out
    check_exit 2 'a name through a symlink that points out is not archived' "$ARCHIVE_INBOX" --repo "$clear_repo" link-out/kept.md
    check 'outside' "$(<"$outside/kept.md")" 'a symlink out moves nothing outside the inbox'
else
    echo 'skipped 6 symlink checks: this account cannot create symlinks'
fi

# A dashboard project keeps triaged and archived entries in folders of the inbox
folder_repo=$(new_inbox_repo)
mkdir -p "$folder_repo/.agent/inbox/triaged" "$folder_repo/.agent/inbox/archived"
printf 'read\n' > "$folder_repo/.agent/inbox/triaged/read.md"
printf 'old\n' > "$folder_repo/.agent/inbox/archived/old.md"
printf 'older plan\n' > "$folder_repo/.agent/inbox/triaged/plan.md"
printf 'twice\n' > "$folder_repo/.agent/inbox/triaged/both.md"
printf 'twice\n' > "$folder_repo/.agent/inbox/archived/both.md"
check 'archived triaged/read.md to .agent/doc/_archive/triaged/read.md' "$(bash "$ARCHIVE_INBOX" --repo "$folder_repo" read.md)" 'a bare name is found in triaged/'
check 'deleted archived/old.md' "$(bash "$CLEAR_INBOX" --repo "$folder_repo" old.md)" 'a bare name is found in archived/'
check 'deleted plan.md' "$(bash "$CLEAR_INBOX" --repo "$folder_repo" plan.md)" 'a bare name the inbox itself holds is that file'
check 'older plan' "$(<"$folder_repo/.agent/inbox/triaged/plan.md")" 'the same name in a folder stays'
before=$(list_tree "$folder_repo")
check_exit 2 'a bare name in both folders is rejected' "$CLEAR_INBOX" --repo "$folder_repo" both.md
check_exit 2 'a bare name in both folders is not archived' "$ARCHIVE_INBOX" --repo "$folder_repo" both.md
check "$before" "$(list_tree "$folder_repo")" 'a name in both folders deletes and moves nothing'

printf '%s/%s passed\n' "$((total - failed))" "$total"
[[ $failed -eq 0 ]]
