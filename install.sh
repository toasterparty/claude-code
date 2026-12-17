#!/usr/bin/env bash
# Install/upgrade Claude Code and deploy this repo's config into ~/.claude.
set -euo pipefail

LATEST_COMMIT_URL="https://api.github.com/repos/toasterparty/claude-code/commits/main"
RAW_URL="https://raw.githubusercontent.com/toasterparty/claude-code"
CLAUDE_DIR="${CLAUDE_DIR:-$HOME/.claude}"
TMP_DIR=""

log() { printf '==> %s\n' "$*" >&2; }
cleanup() { [ -z "$TMP_DIR" ] || rm -rf "$TMP_DIR"; }
trap cleanup EXIT

check_requirements() {
    local missing=() cmd
    for cmd in curl tar jq; do
        command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
    done
    if [ "${#missing[@]}" -ne 0 ]; then
        log "ERROR: missing required command(s): ${missing[*]}"
        log "       Install them and re-run (apt-get install <cmd> / brew install <cmd>)."
        exit 1
    fi
}

install_claude_code() {
    [ -x "$HOME/.local/bin/claude" ] && PATH="$HOME/.local/bin:$PATH"
    if command -v claude >/dev/null 2>&1; then
        log "Updating Claude Code"
        claude update
    else
        log "Installing Claude Code"
        curl -fsSL https://claude.ai/install.sh | bash
    fi
}

# Deploys the config at the commit main points at, through the same update-config.sh the session-start
# hook runs to keep it there.
deploy_config() {
    local commit update_script
    commit="$(curl -fsSL "$LATEST_COMMIT_URL" | jq -r '.sha')"
    log "Deploying config from commit $commit into $CLAUDE_DIR"
    TMP_DIR="$(mktemp -d)"
    update_script="$TMP_DIR/update-config.sh"
    curl -fsSL "$RAW_URL/$commit/claude-code/deploy/update-config.sh" -o "$update_script"
    bash "$update_script" --commit "$commit" --claude-dir "$CLAUDE_DIR"
}

main() {
    check_requirements
    install_claude_code
    deploy_config
    log "Done."
}

# Last, so bash has read the whole script from the pipe before a command in it can read stdin.
main "$@"
