#!/usr/bin/env bash
# Pauses a session and its subagents, or lifts the pause with --off, through the session reserve's state,
# which hooks/session-reserve.sh and .ps1 read on each tool call. Without --until a pause lasts until the
# user's next prompt, and --off exempts the session from the reserve until the open usage window resets.
# --until takes "window" for that reset, or any time `date -d` reads. Prints one line saying what it set,
# with the timer command that resumes the session where the pause has an end.
set -euo pipefail
shopt -s nullglob
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
source "$SCRIPT_DIR/../../hooks/session-reserve.sh"

usage() {
    echo "Usage: $0 --session <id> [--off] [--until <window|time>]" >&2
    exit 2
}

format_time() {
    date -d "@$1" +%Y-%m-%dT%H:%M
}

# Prints the epoch a --until value names, or exits when it names no future time.
resolve_until() {
    local when="$1" now="$2" until
    if [[ $when == window ]]; then
        until="$(calc_window_end "$now" "$(load_line "$RESERVE_STATE_DIR/usage")")"
        [[ -n $until ]] || { echo "Error: --until window: the usage cache shows no open 5-hour window" >&2; exit 1; }
        printf '%s' "$until"
        return
    fi
    until="$(date -d "$when" +%s 2>/dev/null)" || { echo "Error: --until '$when': date -d cannot read it" >&2; exit 2; }
    ((until > now)) || { echo "Error: --until '$when' is $(format_time "$until"), already past" >&2; exit 2; }
    printf '%s' "$until"
}

# Pauses the session until an epoch or, given "prompt", until the user's next prompt. A pause set by hand
# outlasts any exemption the session held, and every agent of the session is told of it afresh.
save_hibernate() {
    local session_dir="$1" until="$2"
    mkdir -p "$session_dir"
    rm -f "$session_dir/exempt" "$session_dir/"*.notice
    printf '%s\n' "$until" > "$session_dir/hibernate"
}

session_id=""
until_arg=""
is_off=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --session) [[ $# -ge 2 ]] || usage; session_id=$2; shift 2 ;;
        --until) [[ $# -ge 2 ]] || usage; until_arg=$2; shift 2 ;;
        --off) is_off=1; shift ;;
        *) echo "Error: unknown argument '$1'" >&2; usage ;;
    esac
done
[[ $session_id =~ $ID_PATTERN ]] || { echo "Error: --session '$session_id' is not a session id" >&2; exit 2; }

now="$(date +%s)"
session_dir="$RESERVE_STATE_DIR/sessions/$session_id"

if ((is_off)); then
    if [[ -n $until_arg ]]; then
        until="$(resolve_until "$until_arg" "$now")"
    else
        until="$(calc_window_end "$now" "$(load_line "$RESERVE_STATE_DIR/usage")")"
    fi
    save_resumed "$session_dir" "$until"
    if [[ -n $until ]]; then
        echo "Resumed, exempt from the session reserve until $(format_time "$until")"
    else
        echo "Resumed, with no exemption: the usage cache shows no open 5-hour window"
    fi
    exit 0
fi

if [[ -z $until_arg ]]; then
    save_hibernate "$session_dir" prompt
    echo "Hibernating until the user's next prompt"
    exit 0
fi
until="$(resolve_until "$until_arg" "$now")"
save_hibernate "$session_dir" "$until"
echo "Hibernating until $(format_time "$until"). Timer: sleep \$(( $((until + WAKE_MARGIN_S)) - \$(date +%s) ))"
