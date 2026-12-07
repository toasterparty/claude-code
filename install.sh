#!/usr/bin/env bash
# Install/upgrade Claude Code and deploy this repo's config into ~/.claude.
set -euo pipefail

LATEST_COMMIT_URL="https://api.github.com/repos/toasterparty/claude-code/commits/main"
REPO_ARCHIVE_URL="https://github.com/toasterparty/claude-code/archive"
CLAUDE_DIR="${CLAUDE_DIR:-$HOME/.claude}"
TMP_DIR=""
SRC=""
COMMIT=""

log() { printf '==> %s\n' "$*" >&2; }
cleanup() { [ -n "$TMP_DIR" ] && rm -rf "$TMP_DIR"; }
trap cleanup EXIT

# Fail fast if any external command this script depends on is missing.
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

# Download the repo at the commit main points at and set SRC to the config directory within it.
# Pinning the commit lets the session-start hook compare the deployed config against main.
resolve_source() {
    COMMIT="$(curl -fsSL "$LATEST_COMMIT_URL" | jq -r '.sha')"
    local archive="$REPO_ARCHIVE_URL/$COMMIT.tar.gz"
    log "Downloading config from $archive"
    TMP_DIR="$(mktemp -d)"
    curl -fsSL "$archive" | tar -xz -C "$TMP_DIR"
    SRC="$TMP_DIR/claude-code-$COMMIT/claude-code"
}

# Enforce the keys from the tracked settings.json onto the user's existing file,
# preserving any keys the user set that we don't specify.
merge_settings() {
    local tracked="$1" target="$2"
    [ -f "$tracked" ] || return 0
    local current='{}' tmp_out resolved
    [ -f "$target" ] && current="$(cat "$target")"
    resolved="$(mktemp)"
    resolve_hook_placeholders "$tracked" >"$resolved"
    tmp_out="$(mktemp)"
    if jq -s '.[0] * .[1]' <(printf '%s' "$current") "$resolved" >"$tmp_out"; then
        mv "$tmp_out" "$target"
    else
        rm -f "$tmp_out"
        log "WARNING: could not parse existing settings.json; left it untouched."
    fi
    rm -f "$resolved"
}

# Hook and status line commands need an absolute path, which only exists once CLAUDE_DIR is resolved,
# so the tracked settings.json carries a placeholder instead. The agent-dashboard hook names the binary
# where the dashboard's setup page installs it, the same for every Claude home of the user.
resolve_hook_placeholders() {
    jq --arg permission_gate "bash \"$CLAUDE_DIR/hooks/permission-gate.sh\"" \
        --arg guidance_gate "bash \"$CLAUDE_DIR/hooks/guidance-gate.sh\"" \
        --arg session_start "bash \"$CLAUDE_DIR/hooks/session-start.sh\"" \
        --arg agenda_reminder "bash \"$CLAUDE_DIR/hooks/agenda-reminder.sh\"" \
        --arg status_line "bash \"$CLAUDE_DIR/hooks/status-line.sh\"" \
        --arg session_reserve "bash \"$CLAUDE_DIR/hooks/session-reserve.sh\"" \
        --arg session_reserve_poll "bash \"$CLAUDE_DIR/hooks/session-reserve-poll.sh\"" \
        --arg agent_dashboard_hook "\"$HOME/.local/bin/agent-dashboard\" hook" \
        'walk(if . == "{{PERMISSION_GATE}}" then $permission_gate elif . == "{{GUIDANCE_GATE}}" then $guidance_gate elif . == "{{SESSION_START}}" then $session_start elif . == "{{AGENDA_REMINDER}}" then $agenda_reminder elif . == "{{STATUS_LINE}}" then $status_line elif . == "{{SESSION_RESERVE}}" then $session_reserve elif . == "{{SESSION_RESERVE_POLL}}" then $session_reserve_poll elif . == "{{AGENT_DASHBOARD_HOOK}}" then $agent_dashboard_hook else . end)' "$1"
}

# Replace each top-level entry of $CLAUDE_DIR that this repo owns with a fresh copy from $src,
# so entries removed from $src (e.g. a deleted languages/*.md) don't linger in $CLAUDE_DIR.
sync_config() {
    local src="$1" f name dest
    log "Deploying config into $CLAUDE_DIR"
    mkdir -p "$CLAUDE_DIR"
    while IFS= read -r -d '' f; do
        name="$(basename "$f")"
        [ "$name" = "settings.json" ] && continue
        dest="$CLAUDE_DIR/$name"
        rm -rf "$dest"
        cp -rf "$f" "$dest"
    done < <(find "$src" -mindepth 1 -maxdepth 1 -print0)
    merge_settings "$src/settings.json" "$CLAUDE_DIR/settings.json"
    printf '%s\n' "$COMMIT" > "$CLAUDE_DIR/.deployed-commit"
}

check_requirements
install_claude_code
resolve_source
sync_config "$SRC"
log "Done."
