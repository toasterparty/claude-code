#!/usr/bin/env bash
# Status line (Linux/MacOS): the recommended commit title of the repo the session is in, as
# `practices/commit-title.sh --suggest` gives it, the same title the dashboard's commit box starts from.
# Prints nothing outside a git repo or with no title to suggest.
#
# Every change here is mirrored in status-line.ps1, and test/run-status-line-tests.* must pass on both.
set -euo pipefail

COMMIT_TITLE="$(dirname -- "${BASH_SOURCE[0]}")/../practices/commit-title.sh"

command -v jq >/dev/null 2>&1 || { echo "Error: 'jq' not found" >&2; exit 1; }

dir="$(jq -r '.workspace.current_dir // ""')"
[[ -n $dir ]] || exit 0
git -C "$dir" rev-parse --show-toplevel >/dev/null 2>&1 || exit 0
bash "$COMMIT_TITLE" --repo "$dir" --suggest
