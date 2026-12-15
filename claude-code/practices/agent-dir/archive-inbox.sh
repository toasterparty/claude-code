#!/usr/bin/env bash
# Moves the named files and directories from <repo>/.agent/inbox/ to <repo>/.agent/doc/_archive/,
# keeping each name's path below the inbox, and prints "archived <name> to <destination>" for each,
# a bare name found in any of the inbox's folders as inbox-names.sh resolves it.
# An archive entry is never overwritten: a name already taken there gets "-2", "-3", ... before a
# file's extension, or after a directory's name. Names are relative to the inbox for the reason
# clear-inbox.sh gives, and every name is checked before the first move, so a missing name, or one
# that resolves outside the inbox, moves nothing.
set -euo pipefail
shopt -s nullglob
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
source "$SCRIPT_DIR/inbox-names.sh"

# Prints dest, or where dest is taken, the first of dest's stem with -2, -3, ... appended that is free
calc_free_dest() {
    local src_path=$1 dest=$2 dir base stem ext n=2
    [[ -e "$dest" || -L "$dest" ]] || { echo "$dest"; return; }
    dir=$(dirname -- "$dest")
    base=$(basename -- "$dest")
    stem=$base
    ext=""
    if [[ -f "$src_path" &&"$base" == ?*.* ]]; then
        stem=${base%.*}
        ext=.${base##*.}
    fi
    while [[ -e "$dir/$stem-$n$ext" || -L "$dir/$stem-$n$ext" ]]; do
        n=$((n + 1))
    done
    echo "$dir/$stem-$n$ext"
}

parse_inbox_args "$@"
agent_dir=$(dirname -- "$inbox_dir")
archive_dir="$agent_dir/doc/_archive"
for name in "${names[@]}"; do
    source_path="$inbox_dir/$name"
    if [[ ! -e "$source_path" && ! -L "$source_path" ]]; then
        echo "skipped $name: an earlier name in this call moved it"
        continue
    fi
    dest=$(calc_free_dest "$source_path" "$archive_dir/$name")
    mkdir -p -- "$(dirname -- "$dest")"
    mv -- "$source_path" "$dest"
    echo "archived $name to .agent/${dest#"$agent_dir"/}"
done
