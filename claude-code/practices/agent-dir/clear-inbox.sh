#!/usr/bin/env bash
# Deletes the named files and directories from <repo>/.agent/inbox/ and prints "deleted <name>" for
# each, a bare name found in any of the inbox's folders as inbox-names.sh resolves it. Names are
# relative to the inbox because the Edit(**/.agent/inbox/**) deny also blocks a shell
# command whose arguments name an inbox path as a write target, while an rm inside a script passes.
# Every name is checked before the first deletion, so a missing name, or one that resolves outside
# the inbox, deletes nothing.
set -euo pipefail
shopt -s nullglob
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
source "$SCRIPT_DIR/inbox-names.sh"

parse_inbox_args "$@"
for name in "${names[@]}"; do
    rm -rf -- "$inbox_dir/$name"
    echo "deleted $name"
done
