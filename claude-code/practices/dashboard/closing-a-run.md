# Closing a run
Close in this order, because the report names the items the run opened:
1. Add the items the run leaves open, and raise its open questions, each with `--report <name>`.
2. Close the items the run settled with `item resolve` or `item drop`, each with `--report <name>`, its evidence naming the validation that passed.
3. Where the run left a goal's done criteria met and nothing else in it open, ask the user to close it, as `practices/dashboard/goals.md` describes.
4. Complete the draft in one `Write`, after the run's last edit.
5. Submit it with `agent-dashboard report submit <name>`, which prints `submitted <name>.md: opened [14, 15] closed [9]` and deletes the draft. The server fills `opened` and `closed`. A refused submit changes nothing and keeps the draft: fix the draft and submit again.

A subagent closes its own run the same way and names the submitted report in its result. The chat close names the report, not a path or counts, and follows `Chat reports` in `practices/agenda.md`.
