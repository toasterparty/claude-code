---
name: triage
description: Turn a subject, by default the contents of .agent/inbox/, into prioritized agenda items covering all the outstanding work it implies, explicitly or implicitly, through research, raising as decisions what research cannot settle, without judging any design or solution.
argument-hint: "[subject]"
disable-model-invocation: true
---

# Triage

Triage turns a subject into ranked agenda items that cover all the outstanding work it implies, explicitly or implicitly, so that later sessions can take the work up from the agenda alone. You research and record, and make no design or solution judgment: a fix, design, or choice the subject calls for is work an item hands on, never a conclusion this run reaches. What research cannot reach goes to the user as a decision.

Read `practices/agenda.md` first. The run always updates the agenda, through `agent-dashboard`, and never asks whether to. It changes nothing outside `.agent/`, so the dashboard can run it as a read-only session beside others. It asks nothing in chat: the user answers its decisions on the dashboard when they choose, so no answer holds up the run.

## 1. Subject
The argument is the subject: anything that implies work for this project, such as information reachable only through an MCP tool, a newly opened ticket, new failing tests, an investigation report like a risk analysis, a peer's comment, an area of concern, or a recent code change with functional implications. Without an argument, the subject is the inbox: the untriaged entries `agent-dashboard inbox list` names, each a file in `.agent/inbox/` the user submitted from the dashboard or dropped there by hand, each asset or group of related assets triaged in turn. `agent-dashboard inbox list --all` adds the entries triaged or archived before.

Start the report, as `practices/reports.md` describes, with `--skill triage`, and a `--subject` slug for a named subject but none for the inbox. The report is how a later run tells what was triaged, which the agenda cannot show, since no item may name an inbox asset. For the inbox, the dashboard keeps that state too: it offers to triage the inbox while any entry is untriaged, until the close marks each one triaged.

Skip work that already looks triaged, because triaging it again duplicates items: an earlier triage report lists it, found with `agent-dashboard report list --skill triage` and read with `agent-dashboard report show <name>`, or its work is already on the agenda (`agent-dashboard items --all`), in the log (`agent-dashboard log --grep <text>`), or in a doc. Where the whole subject looks triaged, go straight to the close. A user who wants it triaged again says so in the invocation.

## 2. Research
Follow the subject to everything it touches: the code, tests, docs, git history, the agenda, and the outside sources it names, through MCP tools, `gh`, or CI logs. Establish facts, such as whether a test fails and since which commit, what a ticket asks for, which code a comment or concern addresses, or what a change altered for its callers. Then list the work: what the subject asks for, and what it implies without saying, such as the tests, docs, and callers a change touches, the mitigations a risk calls for, and the verification a fix will need.

Research that would take a session of its own, such as profiling or a reproduction on hardware, becomes an item rather than a detour: a research item, `--kind research`, where an agent can do it without changing a tracked file, and a user task where only the user can, as `Kinds and blockers` in `practices/agenda.md` describes. A wait on an event outside the agenda, such as an upstream release, is a research item dated with `--not-before` that blocks the work waiting on it. A choice between fixes or designs stays open for whoever owns it: record the options research found as sub-bullets, with no lean, and raise a choice the user owns, as `practices/decisions.md` sorts them, as its own decision whose question lays out those options, as `Decisions` in `practices/agenda.md` describes.

## 3. Raise
Once more research would not change the list, raise as a decision, as `Decisions` in `practices/agenda.md` describes, only:
- Each fact the work depends on that research could not reach, such as what a reporter meant, a deadline, or whether a concern applies where the user runs the code. Block the items whose work depends on it
- A rank that changes what gets worked first and that two reasonable orders could each claim. Place the items where your lean puts them and leave them unblocked, since either order lets the work go ahead. Add the work item that reorders them to the user's answer, blocked by the decision, because nothing else carries the answer to the items. The user: "I rank them at a high level trusting the agent to judge simple or low impact prioritization calls". So place simple or low-impact items yourself, along with any order the evidence settles, such as the only doable work going first or a check of the data going before the decisions that rest on it, as uncontestable choices in `practices/decisions.md`

Where nothing is left to raise, go straight to the close.

## 4. Close
Close the run as `Closing a run` in `practices/reports.md` describes. It opens the items covering the work step 2 listed, beside the decisions step 3 raised, and closes none. Write each as `practices/agenda.md` directs, its inbox independence rule included: no item names an inbox asset, and detail too long for sub-bullets is distilled into a doc under `.agent/doc/` that the item links. Where the work is already an item, extend that item with `agent-dashboard item edit <id> --add-sub` rather than adding a second. Insert each item where the ranking puts it, with `--before` or `--after`. Once an inbox entry's items are in, or it is skipped as already triaged, mark it with `agent-dashboard inbox triaged <file name>...`, so the dashboard stops listing it as untriaged and its file moves to `inbox/triaged/`. The body after the front matter is, leaving out an empty section:

```
# Triage <subject, or inbox>

## Triaged
- `<asset>` or <subject> - opened #<id>, #<id>; extended #<id>
- `<asset>` - skipped, already triaged: <where its work lives>
```

Record each call, as `Calls` in `practices/agenda.md` defines one, with `agent-dashboard call add --report <this run's report>` the moment it is made. A placement step 3 leaves to you is routine or uncontestable, so it gets no call. The server lists it under the report's `Decided without asking`, as `Body` in `practices/reports.md` describes, so the body leaves that section out.

Then report in a line or two what the run triaged and the work it found, in words, mentioning the agenda only as `Chat reports` in `practices/agenda.md` allows, with one short line per call listed under `Decided without asking` and per uncontestable choice, and nothing the user already saw this run. Take any step that finishes the triage itself, such as hand-checking its misses, before that, rather than offering it. Offer nothing past triage, such as implementing the items or deleting the inbox assets: the items wait in the queue for the sessions the user dispatches, and every inbox asset stays in place, as `Inbox independence` in `practices/agenda.md` describes.
