# Sourced by clear-inbox.sh and archive-inbox.sh, never run. parse_inbox_args parses
# "--repo <path> <name>..." into inbox_dir, the inbox's real path, and names, each relative to it with
# any trailing slash dropped. A bare name the inbox itself lacks resolves to the one of triaged/ and
# archived/ holding it, the folders a dashboard project keeps triaged and archived entries in. It
# exits before returning unless every name exists inside the inbox, so a caller acts on no name
# unless it can act on all of them.

INBOX_FOLDERS=(triaged archived)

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

# Sets resolved to name, or for a bare name the inbox itself lacks, to its path in the one folder of
# INBOX_FOLDERS holding it
resolve_name() {
    local name=$1 folder found=()
    resolved=$name
    [[ "$name" != */* && ! -e "$inbox_dir/$name" && ! -L "$inbox_dir/$name" ]] || return 0
    for folder in "${INBOX_FOLDERS[@]}"; do
        if [[ -e "$inbox_dir/$folder/$name" || -L "$inbox_dir/$folder/$name" ]]; then
            found+=("$folder/$name")
        fi
    done
    if [[ ${#found[@]} -gt 1 ]]; then
        echo "Error: '$name' is in more than one of: ${found[*]}" >&2
        exit 2
    fi
    if [[ ${#found[@]} -eq 1 ]]; then
        resolved=${found[0]}
    fi
}

parse_inbox_args() {
    local repo="" name i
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

    for i in "${!names[@]}"; do
        resolve_name "${names[$i]}"
        names[$i]=$resolved
        validate_name "${names[$i]}"
    done
}
