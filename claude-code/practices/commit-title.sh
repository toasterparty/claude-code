#!/usr/bin/env bash
# Keeps a repo's recommended commit title in <repo>/.agent/commit-title.txt: line 1 the title, line 2
# a hash of the working state it was written for (HEAD, branch, the diff against HEAD, and untracked
# files), and line 3 the branch it was written on, empty on a detached HEAD. With --title, writes the
# file. With --suggest, prints the title the next commit should start from, or nothing. With neither,
# prints "fresh <title>" or "stale <title>", or nothing when no title is stored. A commit, ref switch,
# stash, or edit since the write makes it stale.
set -euo pipefail
shopt -s nullglob inherit_errexit
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )

MAX_TITLE_LEN=72

usage() {
    echo "Usage: $0 --repo <path> [--title <text> | --suggest]" >&2
    exit 2
}

fetch_state_hash() {
    local top=$1 base path untracked=() untracked_files=()
    # An unborn HEAD diffs against the empty tree, so a fresh repo still hashes
    base=$(git -C "$top" rev-parse -q --verify HEAD || git -C "$top" hash-object -t tree /dev/null)
    mapfile -d '' untracked < <(git -C "$top" ls-files -o --exclude-standard -z)
    # A nested repo lists as its directory, which hash-object cannot read
    for path in "${untracked[@]}"; do
        [[ -d "$top/$path" ]] || untracked_files+=("$path")
    done
    {
        echo "$base"
        git -C "$top" branch --show-current
        git -C "$top" -c core.safecrlf=false diff "$base" --binary --no-ext-diff --no-textconv
        ((${#untracked[@]} == 0)) || printf '%s\0' "${untracked[@]}"
        ((${#untracked_files[@]} == 0)) || printf '%s\0' "${untracked_files[@]}" | xargs -0 git -C "$top" hash-object --
    } | git hash-object --stdin
}

write_title() {
    local top=$1 title=$2 title_file=$3 state_hash branch
    [[ -n "$title" ]]|| { echo "Error: --title is empty" >&2; exit 2; }
    [[ "$title" != *$'\n'* ]] || { echo "Error: --title spans more than one line" >&2; exit 2; }
    [[ "$title" != [[:space:]]* && "$title" != *[[:space:]] ]] || { echo "Error: --title has leading or trailing whitespace" >&2; exit 2; }
    ((${#title} <= MAX_TITLE_LEN)) || { echo "Error: --title is ${#title} characters, over $MAX_TITLE_LEN" >&2; exit 2; }
    state_hash=$(fetch_state_hash "$top")
    branch=$(git -C "$top" branch --show-current)
    bash "$SCRIPT_DIR/agent-dir/ensure-layout.sh" --repo "$top" >/dev/null
    printf '%s\n%s\n%s\n' "$title" "$state_hash" "$branch" > "$title_file.tmp"
    mv -f "$title_file.tmp" "$title_file"
}

check_title() {
    local top=$1 title_file=$2 title stored_hash state_hash
    [[ -f "$title_file" ]] || return 0
    { read -r title; read -r stored_hash; } < "$title_file"
    state_hash=$(fetch_state_hash "$top")
    if [[ "$stored_hash" == "$state_hash" ]]; then
        echo "fresh $title"
    else
        echo "stale $title"
    fi
}

# Prints the first line of the message git drafted for a merge in progress, or nothing.
find_merge_title() {
    local top=$1 message_file title=""
    git -C "$top" rev-parse -q --verify MERGE_HEAD >/dev/null || return 0
    message_file=$(git -C "$top" rev-parse --path-format=absolute --git-path MERGE_MSG)
    [[ -f "$message_file" ]] || return 0
    IFS= read -r title < "$message_file" || true
    printf '%s' "$title"
}

# Milliseconds, because the dashboard compares at that precision: a title written within the second of
# HEAD's commit, after it, still shows there. GNU stat first, then BSD stat.
fetch_mtime_ms() {
    local path=$1 mtime seconds fraction
    mtime=$(stat -c %.9Y -- "$path" 2>/dev/null || stat -f %Fm -- "$path")
    seconds=${mtime%%.*}
    fraction=0
    [[ "$mtime" != *.* ]] || fraction=${mtime#*.}
    fraction="${fraction}000"
    echo $((seconds * 1000 + 10#${fraction:0:3}))
}

# Whether the file was last written no later than HEAD's commit, which then already took its title,
# whatever words that commit was made with. False before the first commit.
is_older_than_head() {
    local top=$1 path=$2 head_time
    head_time=$(git -C "$top" log -1 --format=%ct 2>/dev/null) || return 1
    (($(fetch_mtime_ms "$path") <= head_time * 1000))
}

# The rule the dashboard's commit box follows: a merge's drafted title, else the stored title unless it
# was written on another branch or before HEAD's commit. Edits since the write do not hide it.
suggest_title() {
    local top=$1 title_file=$2 merge_title stored=() branch
    merge_title=$(find_merge_title "$top")
    if [[ -n "$merge_title" ]]; then
        echo "$merge_title"
        return 0
    fi
    [[ -f "$title_file" ]] || return 0
    mapfile -t stored < "$title_file"
    [[ -n "${stored[0]:-}" ]] || return 0
    branch=$(git -C "$top" branch --show-current)
    # A file from before line 3 existed names no branch, and counts as written on this one
    [[ "${stored[2]-$branch}" == "$branch" ]] || return 0
    ! is_older_than_head "$top" "$title_file" || return 0
    echo "${stored[0]}"
}

repo=""
suggest=false
while [[ $# -gt 0 ]]; do
    case "$1" in
        --repo) [[ $# -ge 2 ]] || usage; repo=$2; shift 2 ;;
        --title) [[ $# -ge 2 ]] || usage; title=$2; shift 2 ;;
        --suggest) suggest=true; shift ;;
        *) echo "Error: unknown argument '$1'" >&2; usage ;;
    esac
done
[[ -n "$repo" ]] || usage
[[ "$suggest" == false || ! -v title ]] || usage

top=$(git -C "$repo" rev-parse --show-toplevel)
title_file="$top/.agent/commit-title.txt"
if [[ -v title ]]; then
    write_title "$top" "$title" "$title_file"
elif [[ "$suggest" == true ]]; then
    suggest_title "$top" "$title_file"
else
    check_title "$top" "$title_file"
fi
