#!/usr/bin/env bash
# Status line (Linux/MacOS): the open work of the session's dashboard project, as the one line
# `agent-dashboard status` prints in the session's directory, such as "3 unblocked agent tasks | 1
# blocked agent tasks | 2 user actions | 4 user decisions", then the recommended commit title that
# practices/commit-title.sh keeps, after three em dashes. The counts are left out wherever the command
# exits non-zero: outside a dashboard project, with its runner down, or with no agent-dashboard on
# PATH. A title the working state has moved past is left out, and so is any title outside a git repo.
# Prints nothing when there is neither.
#
# The 5-hour usage figures in the input, present for Pro and Max accounts once the session has had an
# API response, go to the session reserve's usage cache, which spares session-reserve.sh a
# `claude -p /usage` call.
#
# Every change here is mirrored in status-line.ps1, and test/status-line-cases.tsv must pass on both.

# Sourced before this script defines its own functions, so its main gives way to the one below.
source "$(dirname -- "${BASH_SOURCE[0]}")/session-reserve.sh"

COMMIT_TITLE="$(dirname -- "${BASH_SOURCE[0]}")/../practices/commit-title.sh"
# Three em dashes, UTF-8 encoded: the user made the separator an exception to the ASCII rule ("8b use
# emdashes"). Spelled as bytes so the line prints the same under any locale.
EM_DASH=$'\xe2\x80\x94'
TITLE_SEPARATOR=" $EM_DASH$EM_DASH$EM_DASH "

# Prints the title in one line of commit-title.sh output, or nothing when it is stale or absent.
calc_title_part() {
    local check="$1"
    [[ $check == 'fresh '* ]] || return 0
    printf '%s' "${check#fresh }"
}

join_status_parts() {
    local counts="$1" title="$2"
    printf '%s%s%s' "$counts" "${counts:+${title:+$TITLE_SEPARATOR}}" "$title"
}

# Prints the title part for the repo, or nothing. A failed check costs only the title, never the counts.
fetch_title_part() {
    local repo="$1" check
    [[ -f $COMMIT_TITLE ]] || return 0
    check="$(bash "$COMMIT_TITLE" --repo "$repo" 2>/dev/null)" || return 0
    calc_title_part "$check"
}

# Prints the counts line agent-dashboard gives for the directory, or nothing when it exits non-zero.
# The command finds the project from its working directory, a subdirectory included.
fetch_counts_part() {
    local dir="$1" counts
    counts="$(cd -- "$dir" && agent-dashboard status 2>/dev/null)" || return 0
    printf '%s' "$counts"
}

main() {
    command -v jq >/dev/null 2>&1 || { echo "Error: 'jq' not found" >&2; exit 1; }

    local dir="" used_pct="" resets_at="" repo title=""
    {
        IFS= read -r dir
        IFS= read -r used_pct
        IFS= read -r resets_at
    } < <(jq -r '.workspace.current_dir // "",
        ((.rate_limits.five_hour.used_percentage | numbers | floor) // ""),
        ((.rate_limits.five_hour.resets_at | numbers | floor) // "")') || true
    # A Windows jq ends its lines in CRLF.
    dir="${dir%$'\r'}"
    used_pct="${used_pct%$'\r'}"
    resets_at="${resets_at%$'\r'}"
    if [[ -n $used_pct && -n $resets_at ]]; then
        save_usage_cache "$RESERVE_STATE_DIR" "$(date +%s) $used_pct $resets_at" status-line 2>/dev/null || true
    fi
    [[ -n $dir ]] || return 0
    if repo="$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null)"; then
        title="$(fetch_title_part "$repo")"
    fi
    join_status_parts "$(fetch_counts_part "$dir")" "$title"
}

# Sourcing loads the policy without consuming stdin, which is how the tests drive it.
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    set -euo pipefail
    shopt -s inherit_errexit
    main
fi
