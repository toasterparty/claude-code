---
name: unblock
description: Deprecated and slated for removal, since the `Decisions` and `User tasks` tabs of each project's page on the dashboard are where the user answers decisions and marks user tasks done. Puts this project's open decisions and user tasks to the user in the terminal and records their answers through agent-dashboard.
argument-hint: "[actions|decisions]"
disable-model-invocation: true
---

# Unblock

`/unblock` is deprecated and slated for removal: the `Decisions` and `User tasks` tabs of the project's page on the dashboard are the place to answer decisions and mark user tasks done, from any device and without a session. Open every run with one line saying so. Then serve a user who answers in the terminal anyway:

1. Read `practices/agenda.md` and `practices/decisions.md`. List the open decisions with `agent-dashboard items --all --kind decision` and the user tasks with `agent-dashboard items --all --kind user-task`. The argument `decisions` or `actions` keeps only that list. Where nothing is open, say so and stop.
2. Put the decisions to the user in one reply, at most 8, those blocking the most work first, each with the question `agent-dashboard item show <id>` holds, under the questionnaire rule in `output-styles/concise-plus.md`. A decision `items` marks `not asked` has no question yet: write one from its headline, sub-bullets, and linked doc, and set it with `agent-dashboard decision ask <id> --question -` before asking it. List every user task above the questionnaire as `A1`, `A2`, ..., each label followed by its item ID and the steps that finish it.
3. Record each answer with `agent-dashboard decision answer <id> --text "<the user's words>"`, quoting exactly what they typed, which closes the decision and frees the items it blocked. A `drop` answer closes it with `agent-dashboard item drop <id> --evidence "<the user's words>"`, and a deferred or unmentioned question leaves it open. A user task the user reports done, checked against any evidence you can check yourself, closes with `agent-dashboard item resolve <id> --evidence "<the user's words>"`.
4. Close in a couple of lines with the agenda in counts, as `Chat reports` in `practices/agenda.md` describes, and name those two tabs once more as the place for the rest.
