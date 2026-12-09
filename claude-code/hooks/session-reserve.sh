#!/usr/bin/env bash
# Session reserve hook (Linux/MacOS): keeps the last 10% of the account's 5-hour usage window free for
# the user's own tasks. Once the window is 80% used, every session and subagent is told once to start no
# new subagents or large tasks. Once it is 90% used, each is told once to save its progress, start a timer
# for the reset, and end its turn. Both are notices only and never block a call.
# A prompt the user types into a paused session lifts the pause until the window resets, since by taking
# part the user consents. /hibernate (skills/hibernate/) pauses or resumes a session by hand.
#
# Two registrations in settings.json run this script, told apart by hook_event_name:
#   UserPromptSubmit  a typed prompt lifts its session's pause
#   PreToolUse        tells the calling agent, once per pause, that its session is paused
# The async PostToolUse registration runs session-reserve-poll.sh, which refreshes the usage cache and
# prunes stale session directories.
#
# State lives in <claude home>/session-reserve/, times in epoch seconds:
#   usage                          "<fetched_at> <used_pct> <resets_at>", or "<fetched_at> none" for an
#                                  account without a 5-hour limit, from the refresh.
#                                  Within one window the highest reading stands
#   usage-week                     the 7-day window in the same format, from the same refresh. Only
#                                  agent-dashboard reads it, for display
#   polled_at, poll.lock           when the refresh last ran claude, and the lock held while it runs
#   pruned_at                      when the poll last pruned sessions/
#   log, log.old                   "<epoch> <cache file> <source> <usage line>" when a reading moves the
#                                  percentage or the reset, "<epoch> notice <session> <agent> <pause>" when
#                                  an agent is told, "<epoch> consent <session> <pause>" when a prompt
#                                  lifts a pause. log becomes log.old past LOG_MAX_BYTES
#   sessions/<id>/hibernate        "<until>" or "prompt", from /hibernate
#   sessions/<id>/exempt           "<until>": no reserve pause before then
#   sessions/<id>/<agent>.notice   the pause <agent>, "main" or an agent_id, was last told of
# A session directory goes once nothing in it changed for SESSION_STALE_S and it holds no pause or
# exemption still to come. Its hooks recreate it when they next need it.
#
# Every change here is mirrored in session-reserve.ps1, and test/session-reserve-cases.tsv must pass on both.

RESERVE_STATE_DIR="$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )/.." &> /dev/null && pwd )/session-reserve"

THRESHOLD_PCT=90
EARLY_WARNING_PCT=80
# Usage grows about a point a minute under several busy sessions, so a reading in this range is refreshed
# every FAST_POLL_INTERVAL_S, where a 5-minute poll lets the window overshoot the threshold by 5 points.
FAST_POLL_PCT=75
POLL_INTERVAL_S=300
FAST_POLL_INTERVAL_S=60
NO_LIMIT_RECHECK_S=3600
LOG_MAX_BYTES=100000
POLL_TIMEOUT_S=60
LOCK_STALE_S=120
WAKE_MARGIN_S=60
TIMEOUT_STATUS=124
# A reset parsed from a month and day that lands further back than this belongs to the next year.
NEXT_YEAR_AFTER_S=86400
# Two windows' resets lie at least 5 hours apart, so resets closer than half that are one window,
# whatever rounding the /usage report adds.
SAME_WINDOW_S=9000
PRUNE_INTERVAL_S=86400
# Far longer than a window, so every notice in a session directory left this long is of a window reset.
SESSION_STALE_S=86400

ID_PATTERN='^[A-Za-z0-9_-]+$'
EPOCH_PATTERN='^[0-9]+$'
TASK_NOTIFICATION_PATTERN='^[[:space:]]*<task-notification>'
HIBERNATE_COMMAND_PATTERN='^[[:space:]]*/hibernate([[:space:]]|$)'
# The /usage report's lines for the 5-hour and 7-day windows, each followed by USAGE_FIGURES_PATTERN.
SESSION_REPORT_LABEL='Current session:'
WEEK_REPORT_LABEL='Current week (all models):'
USAGE_FIGURES_PATTERN='^ ([0-9]+)% used.* resets ([A-Z][a-z]{2}) ([0-9]{1,2}), ([0-9]{1,2})(:([0-9]{2}))?(am|pm)'

EARLY_NOTICE="Session reserve: this account has used %s%% of its 5-hour usage window, which resets in %s minutes. The last 10%% stays free for the user's own tasks, so start no new subagents or large tasks, finish the unit of work you are on, and expect a wrap-up notice at ${THRESHOLD_PCT}%%."
RESERVE_REASON="Session reserve: this account has used %s%% of its 5-hour usage window, so the rest stays free for the user's own tasks until the window resets in %s minutes."
HIBERNATE_TIMED_REASON='Hibernate: the user paused this session, its subagents included, for %s more minutes.'
HIBERNATE_PROMPT_REASON='Hibernate: the user paused this session, its subagents included, until their next prompt.'
WRAP_UP_TIMED="Wrap up now: save your progress where a later turn will find it, start the timer sleep \$(( %s - \$(date +%%s) )) with the Bash tool's run_in_background parameter, never as a foreground sleep, and end your turn. The timer's completion resumes you."
WRAP_UP_UNTIMED='Wrap up now: save your progress where a later turn will find it, and end your turn.'
SUBAGENT_NOTE="A subagent sets no timer: it ends its turn with a result saying it paused, so its parent can resume it. A subagent's report does not end the pause, but a prompt from the user does."
CONSENT_CONTEXT="Session reserve: the user's prompt resumed this session and its subagents. If a pause timer is running, stop it."

# Prints a file's first line without its line end, or nothing when the file is absent.
load_line() {
    local path="$1" line=""
    [[ -f $path ]] || return 0
    IFS= read -r line < "$path" || true
    printf '%s' "${line%$'\r'}"
}

# Prints the pause a session is in at now: "hibernate <until>" or "hibernate prompt" while /hibernate
# holds it, "reserve" while the usage window is at or past the threshold and no exemption holds, "early"
# while it is at or past the early warning but short of the threshold, or nothing. A reading at or past a
# line holds however old it is, since usage only grows within a window. hibernate, exempt, and usage are
# the contents of those state files, empty where absent.
calc_pause() {
    local now="$1" hibernate="$2" exempt="$3" usage="$4" pct resets_at
    if [[ $hibernate == prompt ]] || { [[ $hibernate =~ $EPOCH_PATTERN ]] && ((now < hibernate)); }; then
        printf 'hibernate %s' "$hibernate"
        return
    fi
    if [[ $exempt =~ $EPOCH_PATTERN ]] && ((now < exempt)); then
        return
    fi
    read -r _ pct resets_at <<< "$usage"
    [[ $pct =~ $EPOCH_PATTERN && $resets_at =~ $EPOCH_PATTERN ]] && ((now < resets_at)) || return 0
    if ((pct >= THRESHOLD_PCT)); then
        printf reserve
    elif ((pct >= EARLY_WARNING_PCT)); then
        printf early
    fi
}

# Prints the epoch the open usage window resets at, or nothing when the cache shows no open window.
calc_window_end() {
    local now="$1" usage="$2" pct resets_at
    read -r _ pct resets_at <<< "$usage"
    if [[ $pct =~ $EPOCH_PATTERN && $resets_at =~ $EPOCH_PATTERN ]] && ((now < resets_at)); then
        printf '%s' "$resets_at"
    fi
}

# Prints resume when a prompt lifts its session's pause, else skip. Only a person typing consents: a
# headless run's prompt comes from whatever launched it, a <task-notification> from a finished
# background task, and a /hibernate command sets the pause itself. The early warning is no pause, so a
# prompt neither lifts it nor exempts the session from the reserve to come.
calc_consent() {
    local pause="$1" is_headless="$2" prompt="$3"
    if [[ -z $pause || $pause == early || $is_headless -eq 1 || $prompt =~ $TASK_NOTIFICATION_PATTERN || $prompt =~ $HIBERNATE_COMMAND_PATTERN ]]; then
        printf skip
        return
    fi
    printf resume
}

calc_minutes_until() {
    local now="$1" until="$2"
    printf '%s' "$(((until - now + 59) / 60))"
}

# Prints the notice for a pause from calc_pause. usage is the cache line behind a reserve pause.
calc_notice() {
    local pause="$1" now="$2" usage="$3" pct resets_at until
    case $pause in
        early)
            read -r _ pct resets_at <<< "$usage"
            printf "$EARLY_NOTICE" "$pct" "$(calc_minutes_until "$now" "$resets_at")"
            return
            ;;
        reserve)
            read -r _ pct resets_at <<< "$usage"
            printf "$RESERVE_REASON"'\n' "$pct" "$(calc_minutes_until "$now" "$resets_at")"
            printf "$WRAP_UP_TIMED"'\n' "$((resets_at + WAKE_MARGIN_S))"
            ;;
        'hibernate prompt')
            printf '%s\n%s\n' "$HIBERNATE_PROMPT_REASON" "$WRAP_UP_UNTIMED"
            ;;
        *)
            until="${pause#hibernate }"
            printf "$HIBERNATE_TIMED_REASON"'\n' "$(calc_minutes_until "$now" "$until")"
            printf "$WRAP_UP_TIMED"'\n' "$((until + WAKE_MARGIN_S))"
            ;;
    esac
    printf '%s' "$SUBAGENT_NOTE"
}

# Lifts a session's pause and, given an epoch, exempts it from the reserve until then. Every agent of the
# session is told of its next pause afresh.
save_resumed() {
    local session_dir="$1" exempt_until="$2"
    rm -f "$session_dir/hibernate" "$session_dir/"*.notice
    [[ -n $exempt_until ]] || return 0
    mkdir -p "$session_dir"
    printf '%s\n' "$exempt_until" > "$session_dir/exempt"
}

# Writes a one-line file only where none exists, and fails where one does, so of concurrent callers
# exactly one writes it.
save_new_file() {
    local path="$1" line="$2"
    ( set -o noclobber; printf '%s\n' "$line" > "$path" ) 2>/dev/null
}

# Prints the usage cache line to store when a new reading meets the stored one. Within one window the
# higher percentage stands, since a reading that lags behind must not lift a pause, so no agent
# hears one pause twice. A no-limit verdict, likelier a failed /usage run, never displaces an open
# window. The line always takes the new fetched_at.
calc_merged_usage() {
    local stored="$1" new="$2" fetched_at pct resets_at stored_pct stored_resets_at gap merged
    read -r fetched_at pct resets_at <<< "$new"
    read -r _ stored_pct stored_resets_at <<< "$stored"
    if [[ ! $stored_pct =~ $EPOCH_PATTERN || ! $stored_resets_at =~ $EPOCH_PATTERN ]]; then
        printf '%s' "$new"
        return
    fi
    local kept="$fetched_at $stored_pct $stored_resets_at"
    merged="$new"
    if [[ $pct == none ]]; then
        if ((fetched_at < stored_resets_at)); then merged="$kept"; fi
        printf '%s' "$merged"
        return
    fi
    gap=$((resets_at - stored_resets_at))
    if ((stored_pct > pct && gap < SAME_WINDOW_S && -gap < SAME_WINDOW_S)); then
        merged="$kept"
    fi
    printf '%s' "$merged"
}

# Appends "<epoch> <entry>" to the state directory's log, which answers after the fact how late a pause
# came. The log is best effort and never fails its caller. A log past LOG_MAX_BYTES becomes log.old.
save_log_entry() {
    local state_dir="$1" entry="$2" log="$1/log"
    {
        mkdir -p "$state_dir"
        if [[ -f $log ]] && (($(wc -c < "$log") > LOG_MAX_BYTES)); then
            mv -f "$log" "$log.old"
        fi
        printf '%s %s\n' "$(date +%s)" "$entry" >> "$log"
    } 2>/dev/null || true
}

# Merges a reading into a usage cache file, usage unless named, and replaces the file in one rename, so a
# reader never sees half a line. A writer racing another may still lose the higher reading, which costs
# one repeated notice. A reading that moves the percentage or the reset goes in the log, as
# "<file> <source> <line>", where source names the writer, as "poll".
save_usage_cache() {
    local state_dir="$1" line="$2" source="$3" file="${4:-usage}" stored merged
    mkdir -p "$state_dir"
    stored="$(load_line "$state_dir/$file")"
    merged="$(calc_merged_usage "$stored" "$line")"
    printf '%s\n' "$merged" > "$state_dir/$file.$$"
    mv -f "$state_dir/$file.$$" "$state_dir/$file"
    if [[ ${stored#* } != "${merged#* }" ]]; then
        save_log_entry "$state_dir" "$file $source $merged"
    fi
}

# True when a session directory last changed at modified_at holds nothing that can still matter at now:
# no pause or exemption still to come, and notices only of windows long reset.
is_session_stale() {
    local now="$1" modified_at="$2" hibernate="$3" exempt="$4"
    ((now - modified_at >= SESSION_STALE_S)) || return 1
    [[ $hibernate != prompt ]] || return 1
    if [[ $hibernate =~ $EPOCH_PATTERN ]] && ((now < hibernate)); then
        return 1
    fi
    if [[ $exempt =~ $EPOCH_PATTERN ]] && ((now < exempt)); then
        return 1
    fi
}

# Removes stale session directories, at most once per PRUNE_INTERVAL_S. A directory's last change is the
# newest time of it and its files, since rewriting a file in place leaves the directory's own alone.
remove_stale_sessions() {
    local state_dir="$1" now="$2" sessions_dir="$1/sessions" pruned_at modified_at entry id
    local -A newest=()
    pruned_at="$(load_line "$state_dir/pruned_at")"
    if [[ $pruned_at =~ $EPOCH_PATTERN ]] && ((now - pruned_at < PRUNE_INTERVAL_S)); then
        return 0
    fi
    [[ -d $sessions_dir ]] || return 0
    printf '%s\n' "$now" > "$state_dir/pruned_at"
    while read -r modified_at entry; do
        id="${entry%%/*}"
        modified_at="${modified_at%.*}"
        [[ $id =~ $ID_PATTERN && -d $sessions_dir/$id ]] || continue
        if ((modified_at > ${newest[$id]:-0})); then
            newest[$id]=$modified_at
        fi
    done < <(find "$sessions_dir" -mindepth 1 -maxdepth 2 -printf '%T@ %P\n')
    for id in "${!newest[@]}"; do
        is_session_stale "$now" "${newest[$id]}" "$(load_line "$sessions_dir/$id/hibernate")" "$(load_line "$sessions_dir/$id/exempt")" || continue
        rm -rf "${sessions_dir:?}/${id:?}"
    done
}

# Prints "<used_pct> <resets_at>" from the line of a /usage report that starts with label,
# SESSION_REPORT_LABEL or WEEK_REPORT_LABEL, "none" when the report has no such line, as for an account
# without that limit, or nothing when the line does not parse. The report gives a month and day in the
# machine's time zone, which takes the year of now.
calc_usage_from_report() {
    local report="$1" now="$2" label="$3" line="" year resets_at
    while IFS= read -r line; do
        line="${line%$'\r'}"
        if [[ $line == "$label"* ]]; then
            break
        fi
        line=""
    done <<< "$report"
    if [[ -z $line ]]; then
        printf none
        return
    fi
    [[ ${line#"$label"} =~ $USAGE_FIGURES_PATTERN ]] || return 0
    local pct="${BASH_REMATCH[1]}" month="${BASH_REMATCH[2]}" day="${BASH_REMATCH[3]}"
    local clock="${BASH_REMATCH[4]}:${BASH_REMATCH[6]:-00}${BASH_REMATCH[7]}"
    year="$(date -d "@$now" +%Y)"
    resets_at="$(date -d "$month $day $year $clock" +%s)" || return 0
    if ((resets_at < now - NEXT_YEAR_AFTER_S)); then
        resets_at="$(date -d "$month $day $((year + 1)) $clock" +%s)" || return 0
    fi
    printf '%s %s' "$pct" "$resets_at"
}

# Prints the seconds a reading and a poll stay fresh: FAST_POLL_INTERVAL_S while an open window's reading
# is at or past FAST_POLL_PCT, else POLL_INTERVAL_S.
calc_poll_interval() {
    local now="$1" usage="$2" pct resets_at
    read -r _ pct resets_at <<< "$usage"
    if [[ $pct =~ $EPOCH_PATTERN && $resets_at =~ $EPOCH_PATTERN ]] && ((pct >= FAST_POLL_PCT && now < resets_at)); then
        printf '%s' "$FAST_POLL_INTERVAL_S"
        return
    fi
    printf '%s' "$POLL_INTERVAL_S"
}

# True when the refresh should run claude, given the usage cache line. A 5-hour reading
# at or past the threshold needs no refresh before its reset, since usage only grows. Otherwise the
# 5-hour reading's age decides, since a poll writes the 7-day reading beside it.
is_poll_due() {
    local now="$1" usage="$2" polled_at="$3" fetched_at pct resets_at interval
    interval="$(calc_poll_interval "$now" "$usage")"
    if [[ $polled_at =~ $EPOCH_PATTERN ]] && ((now - polled_at < interval)); then
        return 1
    fi
    read -r fetched_at pct resets_at <<< "$usage"
    [[ $fetched_at =~ $EPOCH_PATTERN ]] || return 0
    if [[ $pct == none ]]; then
        ((now - fetched_at >= NO_LIMIT_RECHECK_S))
        return
    fi
    if [[ $(calc_pause "$now" "" "" "$usage") == reserve ]]; then
        return 1
    fi
    ((now - fetched_at >= interval))
}

# Takes the poll lock, a file created only where absent, holding the epoch it was taken at. A lock older
# than LOCK_STALE_S, or unreadable, was left by a poll that was killed, since a poll ends within
# POLL_TIMEOUT_S, and is taken over.
take_poll_lock() {
    local lock="$1" now="$2" taken_at
    if [[ -e $lock ]]; then
        taken_at="$(load_line "$lock")"
        if [[ ! $taken_at =~ $EPOCH_PATTERN ]] || ((now - taken_at >= LOCK_STALE_S)); then
            rm -f "$lock"
        fi
    fi
    save_new_file "$lock" "$now"
}

give_poll_lock() {
    rm -f "$1"
}

# Prints what `claude -p /usage` reports for this Claude home, or fails when claude is missing or runs
# past POLL_TIMEOUT_S. The child runs no hooks, so it cannot recurse into this one. It drops the calling
# session's CLAUDE* variables, which tie a process to that session, except CLAUDE_CONFIG_DIR, which
# names this home whenever the session was started with it. Setting it for the default home instead
# would move .claude.json from ~ into ~/.claude, where it is not.
fetch_usage_report() {
    local unset_args=() name report status=0
    command -v claude >/dev/null 2>&1 || return 1
    for name in $(compgen -e); do
        if [[ $name == CLAUDE* && $name != CLAUDE_CONFIG_DIR ]]; then
            unset_args+=(-u "$name")
        fi
    done
    report="$(env "${unset_args[@]}" MSYS_NO_PATHCONV=1 timeout "$POLL_TIMEOUT_S" \
        claude --model haiku --settings '{"disableAllHooks":true}' --no-session-persistence -p /usage < /dev/null 2>&1)" || status=$?
    ((status != TIMEOUT_STATUS)) || return 1
    printf '%s' "$report"
}

# is_poll_due on the files of a state directory.
is_poll_due_in() {
    local state_dir="$1" now="$2"
    is_poll_due "$now" "$(load_line "$state_dir/usage")" "$(load_line "$state_dir/polled_at")"
}

# Runs claude for a /usage report and caches both windows it shows, when a poll is due and no other
# process holds the poll lock. A run that times out or fails to start leaves the cache as it was, as does
# a window's line this cannot parse for that window, and the next try waits calc_poll_interval seconds.
refresh_usage() {
    local state_dir="$1" now="$2" lock="$1/poll.lock" report usage week
    is_poll_due_in "$state_dir" "$now" || return 0
    mkdir -p "$state_dir"
    take_poll_lock "$lock" "$now" || return 0
    # Another process may have polled between the check above and taking the lock.
    if ! is_poll_due_in "$state_dir" "$now"; then
        give_poll_lock "$lock"
        return
    fi
    printf '%s\n' "$now" > "$state_dir/polled_at"
    if report="$(fetch_usage_report)"; then
        usage="$(calc_usage_from_report "$report" "$now" "$SESSION_REPORT_LABEL")"
        if [[ -n $usage ]]; then
            save_usage_cache "$state_dir" "$now $usage" poll
        fi
        week="$(calc_usage_from_report "$report" "$now" "$WEEK_REPORT_LABEL")"
        if [[ -n $week ]]; then
            save_usage_cache "$state_dir" "$now $week" poll usage-week
        fi
    fi
    give_poll_lock "$lock"
}

send_context() {
    local event="$1" context="$2"
    jq -cn --arg event "$event" --arg context "$context" '{hookSpecificOutput: {hookEventName: $event, additionalContext: $context}}'
}

main() {
    command -v jq >/dev/null 2>&1 || { echo "Error: 'jq' not found" >&2; exit 1; }

    local event="" session_id="" agent_id="" prompt="" now
    {
        IFS= read -r event
        IFS= read -r session_id
        IFS= read -r agent_id
        IFS= read -r prompt
    } < <(jq -r '.hook_event_name // "", .session_id // "", .agent_id // "", ((.prompt // "") | split("\n") | .[0] // "")') || true
    # A Windows jq ends its lines in CRLF.
    event="${event%$'\r'}"
    session_id="${session_id%$'\r'}"
    agent_id="${agent_id%$'\r'}"
    now="$(date +%s)"

    [[ $session_id =~ $ID_PATTERN ]] || return 0
    [[ -z $agent_id || $agent_id =~ $ID_PATTERN ]] || return 0

    local session_dir="$RESERVE_STATE_DIR/sessions/$session_id" usage pause is_headless=0
    usage="$(load_line "$RESERVE_STATE_DIR/usage")"
    pause="$(calc_pause "$now" "$(load_line "$session_dir/hibernate")" "$(load_line "$session_dir/exempt")" "$usage")"

    if [[ $event == UserPromptSubmit ]]; then
        if [[ ${CLAUDE_CODE_ENTRYPOINT:-} == sdk* ]]; then
            is_headless=1
        fi
        [[ $(calc_consent "$pause" "$is_headless" "$prompt") == resume ]] || return 0
        save_resumed "$session_dir" "$(calc_window_end "$now" "$usage")"
        save_log_entry "$RESERVE_STATE_DIR" "consent $session_id $pause"
        send_context UserPromptSubmit "$CONSENT_CONTEXT"
        return
    fi
    [[ $event == PreToolUse ]] || return 0

    # A marker that outlived its pause is cleared, so the agent hears of the next pause.
    local marker="$session_dir/${agent_id:-main}.notice"
    if [[ -z $pause ]]; then
        if [[ -e $marker ]]; then
            rm -f "$marker"
        fi
        return
    fi
    if [[ -e $marker ]]; then
        local told
        told="$(load_line "$marker")"
        # A marker that reads empty is still being written by another call, which tells the agent.
        [[ -n $told && $told != "$pause" ]] || return 0
        printf '%s\n' "$pause" > "$marker"
    else
        # A batch of read-only calls runs at once, and only the call that writes the marker tells the agent.
        mkdir -p "$session_dir"
        save_new_file "$marker" "$pause" || return 0
    fi
    save_log_entry "$RESERVE_STATE_DIR" "notice $session_id ${agent_id:-main} $pause"
    send_context PreToolUse "$(calc_notice "$pause" "$now" "$usage")"
}

# Sourcing loads the policy without consuming stdin, which is how the tests, the poll, and
# /hibernate use it.
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    set -euo pipefail
    main
fi
