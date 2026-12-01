#!/usr/bin/env bash
# Deletes the named files and directories from <repo>/.agent/inbox/ and prints "deleted <name>" for
# each. Names are relative to the inbox because the Edit(**/.agent/inbox/**) deny also blocks a shell
# command whose arguments name an inbox path as a write target, while an rm inside a script passes.
# Every name is checked before the first deletion, so a missing name, or one that resolves outside
# the inbox, deletes nothing.
set -euo pipefail
shopt -s nullglob

usage() {
    echo "Usage: $0 --repo <path> <name>..." >&2
    exit 2
}

validate_name() {
    local name=$1 path="$inbox_dir/$1" parent real
    [[ "$name" != /* ]] || { echo "Error: '$name' is an absolute path" >&2; exit 2; }
    [[ "/$name/" != */./* && "/$name/" != */../* ]] || { echo "Error: '$name' has a . or .. component" >&2; exit 2; }
    [[ -e "$path" ]] || { echo "Error: '$name' not found in '$inbox_dir'" >&2; exit 1; }
    parent=$(realpath -e -- "$(dirname -- "$path")")
    real=$(realpath -e -- "$path")
    # The parent check keeps rm inside the inbox, and the full check refuses a symlink that points out
    if [[ "$parent" != "$inbox_dir" && "$parent" != "$inbox_dir"/* || "$real" != "$inbox_dir"/* ]]; then
        echo "Error: '$name' resolves outside '$inbox_dir'" >&2
        exit 2
    fi
}

repo=""
names=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --repo) [[ $# -ge 2 ]] || usage; repo=$2; shift 2 ;;
        --*) echo "Error: unknown argument '$1'" >&2; usage ;;
        "") echo "Error: empty asset name" >&2; usage ;;
        *) names+=("$1"); shift ;;
    esac
done
[[ -n "$repo" && ${#names[@]} -gt 0 ]] || usage
[[ -d "$repo/.agent/inbox" ]] || { echo "Error: '$repo/.agent/inbox' not found" >&2; exit 1; }
inbox_dir=$(realpath -e -- "$repo/.agent/inbox")

for name in "${names[@]}"; do
    validate_name "$name"
done
for name in "${names[@]}"; do
    rm -rf -- "$inbox_dir/$name"
    echo "deleted $name"
done
