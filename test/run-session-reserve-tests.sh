#!/usr/bin/env bash
# Asserts session-reserve.sh, session-reserve-poll.sh, and skills/hibernate/hibernate.sh, which writes the
# state the hook reads, against test/session-reserve-cases.tsv and the fixtures below. Run
# run-session-reserve-tests.ps1 for the .ps1 twins.
set -euo pipefail
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
TOP_DIR=$( git -C "$SCRIPT_DIR" rev-parse --show-toplevel )
HOOK="$TOP_DIR/claude-code/hooks/session-reserve.sh"
POLL="$TOP_DIR/claude-code/hooks/session-reserve-poll.sh"
HIBERNATE="$TOP_DIR/claude-code/skills/hibernate/hibernate.sh"

source "$HOOK"
# The parse cases are in US Pacific time, as /usage prints its reset in the machine's zone.
export TZ=PST8PDT,M3.2.0,M11.1.0
MIDDLE_DOT=$'\xc2\xb7'

total=0
failed=0

check() {
    local expected="$1" actual="$2" label="$3"
    total=$((total + 1))
    if [[ $actual != "$expected" ]]; then
        failed=$((failed + 1))
        printf 'FAIL expected=%s actual=%s : %s\n' "$expected" "$actual" "$label"
    fi
}

dash_to_empty() {
    [[ $1 == - ]] || printf '%s' "$1"
}

poll_decision() {
    if is_poll_due "$1" "$2" "$3"; then echo due; else echo skip; fi
}

report_label() {
    case $1 in
        session) printf '%s' "$SESSION_REPORT_LABEL" ;;
        week) printf '%s' "$WEEK_REPORT_LABEL" ;;
        *) printf 'unknown window %s' "$1" ;;
    esac
}

stale_decision() {
    if is_session_stale "$1" "$2" "$3" "$4"; then echo stale; else echo keep; fi
}

while IFS=$'\t' read -r -a fields; do
    if [[ ${#fields[@]} -eq 0 || ${fields[0]} == \#* ]]; then
        continue
    fi
    case ${fields[0]} in
        pause)
            check "$(dash_to_empty "${fields[5]}")" \
                "$(calc_pause "${fields[1]}" "$(dash_to_empty "${fields[2]}")" "$(dash_to_empty "${fields[3]}")" "$(dash_to_empty "${fields[4]}")")" \
                "pause at ${fields[1]} with hibernate=${fields[2]} exempt=${fields[3]} usage='${fields[4]}'"
            ;;
        consent)
            check "${fields[4]}" "$(calc_consent "$(dash_to_empty "${fields[1]}")" "${fields[2]}" "${fields[3]}")" \
                "consent in pause '${fields[1]}' headless=${fields[2]} to '${fields[3]}'"
            ;;
        poll)
            check "${fields[4]}" "$(poll_decision "${fields[1]}" "$(dash_to_empty "${fields[2]}")" "$(dash_to_empty "${fields[3]}")")" \
                "poll at ${fields[1]} with usage='${fields[2]}' polled_at=${fields[3]}"
            ;;
        merge)
            check "${fields[3]}" "$(calc_merged_usage "$(dash_to_empty "${fields[1]}")" "${fields[2]}")" \
                "merge of '${fields[2]}' into '${fields[1]}'"
            ;;
        prune)
            check "${fields[5]}" "$(stale_decision "${fields[1]}" "${fields[2]}" "$(dash_to_empty "${fields[3]}")" "$(dash_to_empty "${fields[4]}")")" \
                "prune at ${fields[1]} of a directory changed at ${fields[2]} with hibernate=${fields[3]} exempt=${fields[4]}"
            ;;
        parse)
            check "$(dash_to_empty "${fields[4]}")" "$(calc_usage_from_report "${fields[3]//\{middot\}/$MIDDLE_DOT}" "${fields[2]}" "$(report_label "${fields[1]}")")" \
                "parse of the ${fields[1]} window at ${fields[2]} from '${fields[3]}'"
            ;;
        *)
            check 'a known case kind' "${fields[0]}" 'case kind'
            ;;
    esac
done < "$SCRIPT_DIR/session-reserve-cases.tsv"

FIXTURE_DIR="$(mktemp -d)"
trap 'rm -rf "$FIXTURE_DIR"' EXIT

# The refresh, with the claude call replaced by a fake that logs each call and prints REPORT. The real
# report of 2026-11-30, trimmed.
REPORT="You are currently using your subscription to power your Claude Code usage

Current session: 27% used $MIDDLE_DOT resets Nov 30, 6:30pm (America/Los_Angeles)
Current week (all models): 4% used $MIDDLE_DOT resets Dec 7, 6am (America/Los_Angeles)"
POLL_LOG="$FIXTURE_DIR/polls"
fetch_usage_report() {
    echo poll >> "$POLL_LOG"
    printf '%s' "$REPORT"
}
poll_count() {
    if [[ -f $POLL_LOG ]]; then wc -l < "$POLL_LOG" | tr -d ' '; else echo 0; fi
}

state="$FIXTURE_DIR/stale"
mkdir -p "$state"
echo '1796079000 20 1796092200' > "$state/usage"
refresh_usage "$state" 1796079600
refresh_usage "$state" 1796079610
check 1 "$(poll_count)" 'a stale cache polls once, and the poll holds off the next'
check '1796079600 27 1796092200' "$(load_line "$state/usage")" 'a poll caches the Current session line'
check '1796079600 4 1796652000' "$(load_line "$state/usage-week")" 'a poll caches the Current week line beside it'
check 1796079600 "$(load_line "$state/polled_at")" 'a poll records when it ran'
check 0 "$([[ -e $state/poll.lock ]] && echo 1 || echo 0)" 'a poll gives its lock back'
log_count() {
    if [[ -f $1/log ]]; then grep -c -- "$2" "$1/log" || true; else echo 0; fi
}
check 1 "$(log_count "$state" ' usage poll 1796079600 27 1796092200$')" 'a poll that moves the percentage logs its reading'
check 1 "$(log_count "$state" ' usage-week poll 1796079600 4 1796652000$')" 'a poll logs its week reading apart'

state="$FIXTURE_DIR/locked"
mkdir -p "$state"
echo 1796079590 > "$state/poll.lock"
refresh_usage "$state" 1796079600
check 1 "$(poll_count)" 'a poll lock another process holds skips the poll'
echo 1796079480 > "$state/poll.lock"
refresh_usage "$state" 1796079600
check 2 "$(poll_count)" 'a poll lock older than a poll can run is taken over'

REPORT='Usage is not available for this account'
state="$FIXTURE_DIR/no-limit"
refresh_usage "$state" 1796079600
check 3 "$(poll_count)" 'a missing cache polls'
check '1796079600 none' "$(load_line "$state/usage")" 'a report without a Current session line caches no limit'
check '1796079600 none' "$(load_line "$state/usage-week")" 'a report without a Current week line caches no weekly limit'
refresh_usage "$state" 1796083100
check 3 "$(poll_count)" 'no limit is not polled again within the hour'

fetch_usage_report() {
    echo poll >> "$POLL_LOG"
    return 1
}
state="$FIXTURE_DIR/timeout"
mkdir -p "$state"
echo '1796079000 20 1796092200' > "$state/usage"
refresh_usage "$state" 1796079600
check '1796079000 20 1796092200' "$(load_line "$state/usage")" 'a poll that times out leaves the cache as it was'
refresh_usage "$state" 1796079660
check 4 "$(poll_count)" 'a poll that timed out waits out the interval'

fetch_usage_report() {
    printf 'Current session: 27%% used %s resets Nov 30, 6:30pm (America/Los_Angeles)' "$MIDDLE_DOT"
}
state="$FIXTURE_DIR/stored-higher"
mkdir -p "$state"
echo '1796079000 30 1796092200' > "$state/usage"
refresh_usage "$state" 1796079600
check '1796079600 30 1796092200' "$(load_line "$state/usage")" 'a poll reading lower than the cache in its window keeps the cache'
check 0 "$(log_count "$state" ' usage ')" 'a reading that leaves the percentage and reset as they were is not logged'

state="$FIXTURE_DIR/log-rotation"
mkdir -p "$state"
head -c 100001 /dev/zero | tr '\0' x > "$state/log"
save_log_entry "$state" 'notice s1 main reserve'
check 1 "$(wc -l < "$state/log" | tr -d ' ')" 'a log past its size limit starts a new file'
check 1 "$([[ -s $state/log.old ]] && echo 1 || echo 0)" 'the full log is kept as log.old'

# Prints the names of the session directories under a state directory.
session_names() {
    local dir names=()
    for dir in "$1"/sessions/*/; do
        dir="${dir%/}"
        names+=("${dir##*/}")
    done
    printf '%s' "${names[*]}"
}

state="$FIXTURE_DIR/prune"
sessions="$state/sessions"
prune_now=1796079600
stale_at=$((prune_now - 90000))
mkdir -p "$sessions/old" "$sessions/prompt" "$sessions/rewritten"
echo reserve > "$sessions/old/main.notice"
echo prompt > "$sessions/prompt/hibernate"
echo reserve > "$sessions/rewritten/main.notice"
touch -d "@$stale_at" "$sessions/old/main.notice" "$sessions/old" "$sessions/prompt/hibernate" "$sessions/prompt" "$sessions/rewritten"
touch -d "@$((prune_now - 3600))" "$sessions/rewritten/main.notice"
remove_stale_sessions "$state" "$prune_now"
check 'prompt rewritten' "$(session_names "$state")" 'prune: removes a stale directory, keeps a pause to come and a file rewritten in place'
check "$prune_now" "$(load_line "$state/pruned_at")" 'prune: records when it ran'
mkdir -p "$sessions/later"
touch -d "@$stale_at" "$sessions/later"
remove_stale_sessions "$state" "$((prune_now + 60))"
check 'later prompt rewritten' "$(session_names "$state")" 'prune: runs at most once per interval'
remove_stale_sessions "$state" "$((prune_now + 86400))"
check 'prompt' "$(session_names "$state")" 'prune: runs again once the interval passes'

# The hook and /hibernate end to end, deployed into a Claude home of their own, on the real clock.
home="$FIXTURE_DIR/home"
mkdir -p "$home/hooks" "$home/skills/hibernate" "$FIXTURE_DIR/bin"
cp "$HOOK" "$POLL" "$home/hooks/"
cp "$HIBERNATE" "$home/skills/hibernate/"
state="$home/session-reserve"
mkdir -p "$state"

# Prints the additionalContext the hook returns for a request, or nothing. entrypoint is the
# CLAUDE_CODE_ENTRYPOINT Claude Code gives the hook: cli in an interactive session, sdk-cli under -p.
hook_context() {
    local request="$1" entrypoint="${2:-cli}" output
    output="$(printf '%s' "$request" | CLAUDE_CODE_ENTRYPOINT="$entrypoint" bash "$home/hooks/session-reserve.sh")"
    # A Windows jq ends its lines in CRLF.
    if [[ -n $output ]]; then
        printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext' | tr -d '\r'
    fi
}

tool_call() {
    local session_id="$1" agent_id="${2:-}"
    printf '{"hook_event_name":"PreToolUse","session_id":"%s","agent_id":"%s","tool_name":"Bash"}' "$session_id" "$agent_id"
}

# Git Bash would rewrite a prompt such as /hibernate into a Windows path on its way to a Windows jq.
prompt() {
    MSYS_NO_PATHCONV=1 jq -cn --arg session_id "$1" --arg prompt "$2" '{hook_event_name: "UserPromptSubmit", session_id: $session_id, prompt: $prompt}'
}

now="$(date +%s)"
resets_at=$((now + 3600))
SUBAGENT_NOTE_TEXT="A subagent sets no timer: it ends its turn with a result saying it paused, so its parent can resume it. A subagent's report does not end the pause, but a prompt from the user does."
reserve_notice="Session reserve: this account has used 92% of its 5-hour usage window, so the rest stays free for the user's own tasks until the window resets in 60 minutes.
Wrap up now: save your progress where a later turn will find it, start the timer sleep \$(( $((resets_at + 60)) - \$(date +%s) )) with the Bash tool's run_in_background parameter, never as a foreground sleep, and end your turn. The timer's completion resumes you.
$SUBAGENT_NOTE_TEXT"
consent_context="Session reserve: the user's prompt resumed this session and its subagents. If a pause timer is running, stop it."

echo "$now 50 $resets_at" > "$state/usage"
check '' "$(hook_context "$(tool_call s1)")" 'end to end: below the threshold a tool call hears nothing'

echo "$now 92 $resets_at" > "$state/usage"
check "$reserve_notice" "$(hook_context "$(tool_call s1)")" 'end to end: at the threshold a tool call hears the notice'
check '' "$(hook_context "$(tool_call s1)")" 'end to end: the session hears the notice once'
check "$reserve_notice" "$(hook_context "$(tool_call s1 a1)")" 'end to end: a subagent hears the notice too'
check '' "$(hook_context "$(tool_call s1 a1)")" 'end to end: the subagent hears it once'

check '' "$(hook_context "$(prompt s1 'carry on')" sdk-cli)" 'end to end: a headless prompt does not consent'
check '' "$(hook_context "$(prompt s1 $'<task-notification>\n<status>completed</status>')")" 'end to end: a task notification does not consent'
check '' "$(hook_context "$(prompt s1 '/hibernate until window')")" 'end to end: the /hibernate command does not consent'
check "$reserve_notice" "$(hook_context "$(tool_call s1 a2)")" 'end to end: after prompts that do not consent, the session is still paused'

check "$consent_context" "$(hook_context "$(prompt s1 'carry on')")" 'end to end: a typed prompt lifts the pause'
check "$resets_at" "$(load_line "$state/sessions/s1/exempt")" 'end to end: the prompt exempts the session until the window resets'
check '' "$(hook_context "$(tool_call s1)")" 'end to end: the exempt session hears nothing'
check '' "$(hook_context "$(tool_call s1 a3)")" 'end to end: its new subagents hear nothing'
check '' "$(hook_context "$(prompt s1 'and another thing')")" 'end to end: a prompt to an exempt session adds nothing'

echo "$((now - 1))" > "$state/sessions/s1/exempt"
check "$reserve_notice" "$(hook_context "$(tool_call s1)")" 'end to end: once the exemption ends, a window past the threshold pauses the session again'

check 2 "$(log_count "$state" ' notice s1 main reserve$')" 'end to end: each notice is logged with its session, agent, and pause'
check 1 "$(log_count "$state" ' consent s1 reserve$')" 'end to end: a consent is logged'

# The early warning is told once, is no pause a prompt can lift, and gives way to the reserve notice.
early_notice="Session reserve: this account has used 85% of its 5-hour usage window, which resets in 60 minutes. The last 10% stays free for the user's own tasks, so start no new subagents or large tasks, finish the unit of work you are on, and expect a wrap-up notice at 90%."
echo "$now 85 $resets_at" > "$state/usage"
check "$early_notice" "$(hook_context "$(tool_call s10)")" 'end to end: at the early warning a tool call hears it'
check '' "$(hook_context "$(tool_call s10)")" 'end to end: the session hears the early warning once'
check '' "$(hook_context "$(prompt s10 'carry on')")" 'end to end: a prompt does not lift the early warning'
check '' "$(load_line "$state/sessions/s10/exempt")" 'end to end: a prompt does not exempt a session from the reserve to come'
echo "$now 92 $resets_at" > "$state/usage"
check "$reserve_notice" "$(hook_context "$(tool_call s10)")" 'end to end: the reserve notice follows the early warning'

# A batch of read-only Bash calls runs at once, so the hooks of several calls by one agent may each
# find its marker absent.
for i in 1 2 3 4 5 6 7 8; do
    hook_context "$(tool_call s7)" > "$FIXTURE_DIR/concurrent.$i" &
done
wait
check 1 "$(cat "$FIXTURE_DIR"/concurrent.* | grep -c '^Session reserve:')" 'end to end: of concurrent tool calls by one agent, one hears the notice'
mkdir -p "$state/sessions/s8"
echo 'hibernate 1000' > "$state/sessions/s8/main.notice"
check "$reserve_notice" "$(hook_context "$(tool_call s8)")" 'end to end: an agent told of an earlier pause hears of the next one'

echo "$now none" > "$state/usage"
check '' "$(hook_context "$(tool_call s9)")" 'end to end: an account without a limit hears nothing'
check '' "$(hook_context "$(tool_call '../s1')")" 'end to end: a session id that is not a safe file name is ignored'

# Pauses set and lifted by hand through hibernate.sh.
hibernate() {
    bash "$home/skills/hibernate/hibernate.sh" "$@" 2>&1
}

echo "$now 50 $resets_at" > "$state/usage"
check "Hibernating until 2099-12-31T16:00. Timer: sleep \$(( 4102444860 - \$(date +%s) ))" \
    "$(hibernate --session s2 --until @4102444800)" 'hibernate: a pause until a time prints its timer'
hibernate --session s2 --until "@$((now + 1800))" > /dev/null
check "Hibernate: the user paused this session, its subagents included, for 30 more minutes.
Wrap up now: save your progress where a later turn will find it, start the timer sleep \$(( $((now + 1860)) - \$(date +%s) )) with the Bash tool's run_in_background parameter, never as a foreground sleep, and end your turn. The timer's completion resumes you.
$SUBAGENT_NOTE_TEXT" "$(hook_context "$(tool_call s2)")" 'hibernate: a session paused until a time hears so below the threshold'
check "Resumed, exempt from the session reserve until 2099-12-31T16:00" \
    "$(hibernate --session s2 --off --until @4102444800)" 'hibernate: off lifts the pause'
check '' "$(load_line "$state/sessions/s2/hibernate")" 'hibernate: off removes the pause'
check 4102444800 "$(load_line "$state/sessions/s2/exempt")" 'hibernate: off exempts the session until its time'
check '' "$(hook_context "$(tool_call s2)")" 'hibernate: a resumed session hears nothing'
echo "$now 50 4102444800" > "$state/usage"
check "Resumed, exempt from the session reserve until 2099-12-31T16:00" \
    "$(hibernate --session s2 --off)" 'hibernate: off without a time exempts the session until the window resets'

check "Hibernating until the user's next prompt" "$(hibernate --session s3)" 'hibernate: a pause without a time waits for a prompt'
check "Hibernate: the user paused this session, its subagents included, until their next prompt.
Wrap up now: save your progress where a later turn will find it, and end your turn.
$SUBAGENT_NOTE_TEXT" "$(hook_context "$(tool_call s3 a1)")" 'hibernate: a session paused until a prompt hears so, with no timer'
check "$consent_context" "$(hook_context "$(prompt s3 'wake up')")" 'hibernate: a typed prompt lifts a pause set by hand'
check '' "$(load_line "$state/sessions/s3/hibernate")" 'hibernate: the prompt removes the pause'

hibernate --session s4 --off --until @4102444800 > /dev/null
hibernate --session s4 > /dev/null
check '' "$(load_line "$state/sessions/s4/exempt")" 'hibernate: a pause set by hand ends an exemption'

past_status=0
hibernate --session s5 --until @1000 > /dev/null || past_status=$?
check 2 "$past_status" 'hibernate: a time in the past is refused'
check '' "$(load_line "$state/sessions/s5/hibernate")" 'hibernate: a refused time sets no pause'
window_status=0
echo "$now none" > "$state/usage"
hibernate --session s5 --until window > /dev/null || window_status=$?
check 1 "$window_status" 'hibernate: until window is refused without an open window'
id_status=0
hibernate --session '../s5' > /dev/null || id_status=$?
check 2 "$id_status" 'hibernate: a session id that is not a safe file name is refused'

# The async refresh end to end through the poll entry point, with a fake claude first on PATH that logs
# its arguments and the session variables it was handed.
cat > "$FIXTURE_DIR/bin/claude" <<EOF
#!/usr/bin/env bash
printf 'args=%s session=%s config=%s\n' "\$*" "\${CLAUDE_CODE_SESSION_ID:-}" "\${CLAUDE_CONFIG_DIR:-}" >> "$FIXTURE_DIR/claude.log"
printf 'Current session: 27%% used \xc2\xb7 resets Nov 30, 6:30pm (America/Los_Angeles)\n'
printf 'Current week (all models): 4%% used \xc2\xb7 resets Dec 7, 6am (America/Los_Angeles)\n'
EOF
chmod +x "$FIXTURE_DIR/bin/claude"
refresh() {
    printf '{"hook_event_name":"PostToolUse","session_id":"s6","tool_name":"Bash"}' \
        | PATH="$FIXTURE_DIR/bin:$PATH" CLAUDE_CODE_SESSION_ID=s6 CLAUDE_CONFIG_DIR=/fixture/home \
            bash "$home/hooks/session-reserve-poll.sh"
}
echo "$((now - 600)) 20 $resets_at" > "$state/usage"
rm -f "$state/polled_at"
mkdir -p "$state/sessions/stale"
touch -d "@$((now - 90000))" "$state/sessions/stale"
check '' "$(refresh)" 'refresh: prints nothing'
check '' "$(refresh)" 'refresh: prints nothing the second time'
check 'args=--model haiku --settings {"disableAllHooks":true} --no-session-persistence -p /usage session= config=/fixture/home' \
    "$(cat "$FIXTURE_DIR/claude.log")" 'refresh: a stale cache runs claude once, with no hooks or saved transcript, keeping only CLAUDE_CONFIG_DIR'
read -r _ cached_pct _ < "$state/usage"
check 27 "$cached_pct" 'refresh: the report lands in the cache'
read -r _ cached_pct _ < "$state/usage-week"
check 4 "$cached_pct" 'refresh: the week lands in its own cache'
check 1 "$(log_count "$state" ' usage poll [0-9]* 27 [0-9]*$')" 'refresh: the reading is logged with its source'
check 0 "$([[ -e $state/sessions/stale ]] && echo 1 || echo 0)" 'refresh: prunes a stale session directory'
check 1 "$([[ -e $state/sessions/s1 ]] && echo 1 || echo 0)" 'refresh: keeps a live session directory'

printf '%s/%s passed\n' "$((total - failed))" "$total"
[[ $failed -eq 0 ]]
