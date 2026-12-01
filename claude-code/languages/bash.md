# Bash (sh)
- Assume Debian family distro
- Scripts may assume passwordless sudo; hand such scripts to the user untested, since sudo is denied to you
- Pass arguments as `--arg`
- Minimize env var reliance
- Never depend on the caller's `pwd`
- Keep console output terse
- Print status with `echo`/`printf`; a helper is fine once several call sites share a prefix or exit
- Start `.sh` files like so (omit `TOP_DIR` when the script doesn't need the repo root):
```sh
#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
TOP_DIR=$( git -C "$SCRIPT_DIR" rev-parse --show-toplevel )
```
- Check required commands like so:
```sh
require_commands() {
    for cmd in "$@"; do
        command -v "$cmd" >/dev/null 2>&1 || { echo "Error: '$cmd' not found" >&2; exit 1; }
    done
}
```
- Update system packages like so:
```sh
apt_update() {
    sudo apt-get -qquy update --allow-releaseinfo-change
    sudo apt-get -qqf install
    sudo dpkg --configure -a
}
```
- Install packages like so:
```sh
apt_install() {
    sudo apt-get -qqfy install "$@"
}
```
- Parse `--arg`-style long options with a `while [[ $# -gt 0 ]]` / `case` loop (`shift 2` for value options, `shift` for flags); error and exit on unknown arguments
- Clean up temp files with `tmp_dir=$(mktemp -d)` and `trap 'rm -rf "$tmp_dir"' EXIT`
- Stop a process by its pid, never with `pkill -f <name>`, which also matches the shell running `pkill`, since that shell's command line contains the name
