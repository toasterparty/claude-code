# Sourced by clear-inbox.sh and archive-inbox.sh, never run. parse_inbox_args parses
# "--repo <path> <name>..." into inbox_dir, the inbox's real path, and names, each relative to it with
# any trailing slash dropped. It exits before returning unless every name exists inside the inbox, so
# a caller acts on no name unless it can act on all of them.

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
    # The parent check keeps the caller inside the inbox, and the full check refuses a symlink that points out
    if [[ "$parent" != "$inbox_dir" && "$parent" != "$inbox_dir"/* || "$real" != "$inbox_dir"/* ]]; then
        echo "Error: '$name' resolves outside '$inbox_dir'" >&2
        exit 2
    fi
}

parse_inbox_args() {
    local repo="" name
    names=()
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --repo) [[ $# -ge 2 ]] || usage; repo=$2; shift 2 ;;
            --*) echo "Error: unknown argument '$1'" >&2; usage ;;
            "") echo "Error: empty asset name" >&2; usage ;;
            *) name=$1; while [[ "$name" == ?*/ ]]; do name=${name%/}; done; names+=("$name"); shift ;;
        esac
    done
    [[ -n "$repo" && ${#names[@]} -gt 0 ]] || usage
    [[ -d "$repo/.agent/inbox" ]] || { echo "Error: '$repo/.agent/inbox' not found" >&2; exit 1; }
    inbox_dir=$(realpath -e -- "$repo/.agent/inbox")

    for name in "${names[@]}"; do
        validate_name "$name"
    done
}
