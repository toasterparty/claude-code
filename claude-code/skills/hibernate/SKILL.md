---
name: hibernate
description: Pause this session and its subagents until the user's next prompt, a set time, or the 5-hour usage window's reset, or lift a pause with `off`, apart from the session reserve's 90% threshold.
argument-hint: "[off] [until <time>|until window]"
disable-model-invocation: true
---

# Hibernate

The session reserve pauses every session once the account's 5-hour usage window is 90% used, and the user's next prompt lifts the pause until the window resets. This skill sets or lifts the same pause by hand. A hook tells each agent of a paused session to wrap up on its next tool call, so the pause reaches subagents already running. The user's arguments: `$ARGUMENTS`.

Run the one command that matches the arguments, with the Bash tool:
- None, to pause until the user's next prompt: `bash "${CLAUDE_SKILL_DIR}/hibernate.sh" --session ${CLAUDE_SESSION_ID}`
- `until <time>`, to pause until then: `bash "${CLAUDE_SKILL_DIR}/hibernate.sh" --session ${CLAUDE_SESSION_ID} --until "<time>"`
- `off`, to lift a pause and keep running through the reserve until the window resets, or with `until <time>` until then: `bash "${CLAUDE_SKILL_DIR}/hibernate.sh" --session ${CLAUDE_SESSION_ID} --off [--until "<time>"]`

`<time>` is `window` for the reset of the 5-hour window, or a time GNU `date -d` reads, such as `5pm`, `tomorrow 09:00`, or `2026-12-01T09:00`. Rewrite the user's words into one of these where they differ, and give a full date where a bare clock time has already passed today, since the script rejects a time in the past.

Then:
- After a pause, save your progress where a later turn will find it. Where the script printed a timer, start it with the Bash tool's `run_in_background` parameter, never as a foreground sleep: its completion resumes you. End your turn with one line saying until when the session is paused.
- After `off`, relay the script's line and carry on with any work the pause stopped.
- If the script fails, relay its error in one line and end your turn.
