#!/usr/bin/env bash
# Status line (Linux/MacOS): the open items on the agenda of the session's repo, counted by kind, as
# "N unblocked agent tasks | N blocked agent tasks | N user actions | N user decisions", with the
# singular noun where N is 1 and a kind with no item left out, then the recommended commit title that
# practices/commit-title.sh keeps, after three em dashes. A title the working state has moved past is
# left out. Prints nothing outside a git repo, or when there is neither an item nor a title.
#
# The agenda is .agent/doc/agenda.md, or agenda/*.md once split. An item is a line opening with
# "- #<digits> " at column 0. Its tags are the inline-code spans that end the line, so a span inside
# the headline is never a tag. The first rule that matches decides an item's kind: `User Decision`,
# then `User Task`, then `blocked by ...` or `blocked: ...`, else unblocked.
#
# The 5-hour usage figures in the input, present for Pro and Max accounts once the session has had an
# API response, go to the session reserve's usage cache, which spares session-reserve.sh a
# `claude -p /usage` call.
#
# Every change here is mirrored in status-line.ps1, and test/status-line-cases.tsv must pass on both.

# Sourced before this script defines its own functions, so its main gives way to the one below.
source "$(dirname -- "${BASH_SOURCE[0]}")/session-reserve.sh"

ITEM_PATTERN='^- #[0-9]+ '
TAG_RUN_PATTERN='(( +`[^`]*`)+) *$'
ITEM_KINDS=('unblocked agent task' 'blocked agent task' 'user action' 'user decision')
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

# Prints the status line for the agenda lines given as arguments, or nothing when none is an item.
calc_status_line() {
    local line tags kind
    local -A counts=()
    for line in "$@"; do
        line="${line%$'\r'}"
        [[ $line =~ $ITEM_PATTERN ]] || continue
        tags=""
        if [[ $line =~ $TAG_RUN_PATTERN ]]; then tags="${BASH_REMATCH[1]}"; fi
        case "$tags" in
            *'`User Decision`'*) kind='user decision' ;;
            *'`User Task`'*) kind='user action' ;;
            *'`blocked by '* | *'`blocked: '*) kind='blocked agent task' ;;
            *) kind='unblocked agent task' ;;
        esac
        counts[$kind]=$((${counts[$kind]:-0} + 1))
    done
    ((${#counts[@]} > 0)) || return 0

    local status_line="" count noun
    for kind in "${ITEM_KINDS[@]}"; do
        count=${counts[$kind]:-0}
        ((count > 0)) || continue
        noun=$kind
        ((count == 1)) || noun+=s
        status_line+="${status_line:+ | }$count $noun"
    done
    printf '%s' "$status_line"
}

main() {
    command -v jq >/dev/null 2>&1 || { echo "Error: 'jq' not found" >&2; exit 1; }

    local dir="" used_pct="" resets_at="" repo file agenda_lines=()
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
    repo="$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null)" || return 0
    for file in "$repo/.agent/doc/agenda.md" "$repo/.agent/doc/agenda/"*.md; do
        [[ -f $file ]] || continue
        mapfile -t -O "${#agenda_lines[@]}" agenda_lines < "$file"
    done
    join_status_parts "$(calc_status_line "${agenda_lines[@]}")" "$(fetch_title_part "$repo")"
}

# Sourcing loads the policy without consuming stdin, which is how the tests drive it.
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    set -euo pipefail
    shopt -s inherit_errexit
    main
fi
