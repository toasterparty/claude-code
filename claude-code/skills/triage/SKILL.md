---
name: triage
description: Turn a subject, by default the contents of .agent/inbox/, into prioritized agenda items covering all the outstanding work it implies, explicitly or implicitly, through research and questions to the user, without judging any design or solution.
argument-hint: "[subject]"
disable-model-invocation: true
---

# Triage

Triage turns a subject into ranked agenda items that cover all the outstanding work it implies, explicitly or implicitly, so that later sessions can take the work up from the agenda alone. You research and record, and make no design or solution judgment: a fix, design, or choice the subject calls for is work an item hands on, never a conclusion this run reaches. Question the user for what research cannot reach.

Read `practices/agenda.md` first. The run always updates the agenda, through `agent-dashboard`, and never asks whether to. Until the close's `Implement now`, it changes nothing outside `.agent/`, so the dashboard can run it as a read-only session.

## 1. Subject
The argument is the subject: anything that implies work for this project, such as information reachable only through an MCP tool, a newly opened ticket, new failing tests, an investigation report like a risk analysis, a peer's comment, an area of concern, or a recent code change with functional implications. Without an argument, the subject is the contents of `.agent/inbox/`, the notes the user sent from the dashboard among them, each asset or group of related assets triaged in turn.

Start the report, as `practices/reports.md` describes, with `--skill triage`, and a `--subject` slug for a named subject but none for the inbox. The report is how a later run tells what was triaged, which the agenda cannot show, since no item may name an inbox asset. The dashboard reads it too: once a triage report with no subject is submitted, it stops offering to triage the notes delivered before it.

Skip work that already looks triaged, because triaging it again duplicates items: an earlier triage report lists it, found with `agent-dashboard report list --skill triage` and read with `agent-dashboard report show <name>`, or its work is already on the agenda (`agent-dashboard items --all`), in the log (`agent-dashboard log --grep <text>`), or in a doc. A skipped inbox asset is likely stale, so the close offers it for deletion. Where the whole subject looks triaged, go straight to the close. A user who wants it triaged again says so in the invocation.

## 2. Research
Follow the subject to everything it touches: the code, tests, docs, git history, the agenda, and the outside sources it names, through MCP tools, `gh`, or CI logs. Establish facts, such as whether a test fails and since which commit, what a ticket asks for, which code a comment or concern addresses, or what a change altered for its callers. Then list the work: what the subject asks for, and what it implies without saying, such as the tests, docs, and callers a change touches, the mitigations a risk calls for, and the verification a fix will need.

Research that would take a session of its own, such as profiling or a reproduction on hardware, becomes an item rather than a detour. A choice between fixes or designs stays open for whoever owns it: record the options research found as sub-bullets, with no lean, and raise a choice the user owns, as `practices/decisions.md` sorts them, as its own decision whose question lays out those options, as `Decisions` in `practices/agenda.md` describes.

## 3. Ask
Once more research would not change the list, open the reply with a sentence or two on what the subject implies, the work in words and counts as `Chat reports` in `practices/agenda.md` describes, never a table of the planned items. The user wants "a short conversation turn with maybe a clarifying question about what action is implied by the data". Then ask, under the questionnaire rule in `output-styles/concise-plus.md`, only:
- Each fact the work depends on that research could not reach, such as what a reporter meant, a deadline, or whether a concern applies where the user runs the code
- A rank that changes what gets worked first and that two reasonable orders could each claim. The user: "I rank them at a high level trusting the agent to judge simple or low impact prioritization calls". So place simple or low-impact items yourself, along with any order the evidence settles, such as the only doable work going first or a check of the data going before the decisions that rest on it, as uncontestable calls in `practices/decisions.md`

Where nothing is left to ask, go straight to the close. Follow up where an answer raises a new question, and stop once nothing left would change the items. Triage always runs attended, so wait for the user's answers rather than placing an asked rank yourself.

## 4. Close
Close the run as `Closing a run` in `practices/reports.md` describes. It opens the items covering the work step 2 listed and closes none. Write each as `practices/agenda.md` directs, its inbox independence rule included: no item names an inbox asset, and detail too long for sub-bullets is distilled into a doc under `.agent/doc/` that the item links. Where the work is already an item, extend that item with `agent-dashboard item edit <id> --add-sub` rather than adding a second. Insert each item where the ranking puts it, with `--before` or `--after`. The body after the front matter is, leaving out an empty section:

```
# Triage <subject, or inbox>

## Triaged
- `<asset>` or <subject> - opened #<id>, #<id>; extended #<id>
- `<asset>` - skipped, already triaged: <where its work lives>

## Decided without asking
- C<call id> <placement or other call> - <the alternative given up>
```

Record each call with `agent-dashboard call add --report <this run's report>` the moment it is made, as `practices/decisions.md` defines logging.

Then report in a line or two, giving the agenda in counts as `Chat reports` in `practices/agenda.md` describes, with one short line per call listed under `Decided without asking`, and nothing the user already saw this run. A step that finishes the triage itself, such as hand-checking its misses, is an evident next step to take rather than offer, as the questionnaire rule in `output-styles/concise-plus.md` describes. Then ask what to do next, offering only these, since each widens the scope past triage, and where only one applies, as the single line the questionnaire rule calls for, such as "Want me to implement the items now?":
- **Implement now** - carry out the items this run opened, top first, in this session. Offer it only where one of them is doable now, neither blocked nor waiting on the user, and never in a session whose brief says it holds a read-only lock
- **Delete the triaged inbox assets** - naming each, both those triaged and those skipped as already triaged. Offer it only where the subject held inbox assets. Delete only on the user's pick, with `bash practices/agent-dir/clear-inbox.sh --repo <repo> <name>...`, each name relative to the inbox
