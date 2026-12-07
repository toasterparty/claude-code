#!/usr/bin/env bash
# Downloads this repo at a commit and deploys its payload into a Claude home with that commit's own
# deploy-config.sh, so a change to deployment, such as a new settings.json placeholder, ships together
# with the payload that needs it.
#
# Every change here is mirrored in update-config.ps1.
set -euo pipefail
shopt -s nullglob

REPO_ARCHIVE_URL='https://github.com/toasterparty/claude-code/archive'
# The session-start hook runs this under its own timeout, which this has to fit within.
DOWNLOAD_TIMEOUT_S=30

commit=''
claude_dir=''
tmp_dir=''

fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }

require_commands() {
    for cmd in "$@"; do
        command -v "$cmd" >/dev/null 2>&1 || fail "'$cmd' not found"
    done
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --commit) commit="${2:-}"; shift 2 ;;
            --claude-dir) claude_dir="${2:-}"; shift 2 ;;
            *) fail "unknown argument '$1'" ;;
        esac
    done
    [[ $commit =~ ^[0-9a-f]{40}$ ]] || fail "--commit '$commit' is not a full commit hash"
    [[ -n $claude_dir ]] || fail '--claude-dir is required'
}

main() {
    require_commands curl tar
    parse_args "$@"
    local payload archive="$REPO_ARCHIVE_URL/$commit.tar.gz"
    tmp_dir="$(mktemp -d)"
    trap 'rm -rf "$tmp_dir"' EXIT
    curl -fsSL --max-time "$DOWNLOAD_TIMEOUT_S" "$archive" | tar -xz -C "$tmp_dir" || fail "could not download $archive"
    payload="$tmp_dir/claude-code-$commit/claude-code"
    [[ -f $payload/deploy/deploy-config.sh ]] || fail "$archive has no claude-code/deploy/deploy-config.sh"
    bash "$payload/deploy/deploy-config.sh" --source "$payload" --commit "$commit" --claude-dir "$claude_dir"
}

main "$@"
