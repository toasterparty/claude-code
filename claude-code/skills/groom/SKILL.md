---
name: groom
description: Bring one dashboard project's agenda, or the goals named, up to date with the repo, into the item format, and into an order and scope worth working from the top - close what is done, fix items, add missing work, reorder, and put to the user what only they can settle, as decisions from a dashboard session and as a questionnaire at a terminal. Changes only the agenda, and outbox files that do not read cold.
argument-hint: "[the goals G1, G2]"
disable-model-invocation: true
---

# Groom

An agenda falls behind its repo and drifts: a commit finishes an item nobody closes, a wait sits in prose, work nobody wrote down goes missing, a blocker sits below what it blocks, goals multiply. Groom brings one project's agenda back in line, so that sessions working it from the top do what the user wants, and the user's queue holds only what is theirs.

Read `practices/agenda.md` first, then `practices/dashboard/run-steps.md`, `practices/dashboard/closing-a-run.md`, `practices/dashboard/goals.md`, `practices/dashboard/order.md`, and `practices/dashboard/reconciling.md`. This skill applies their rules, and names them rather than restating them.

The pass changes the agenda, and the outbox files section 4 names, and nothing else: no tracked file, and nothing under `.agent/` but its report draft and the copies of those files in `scratch/`. The dashboard runs it read-only beside other sessions. The inbox is `/triage`'s: where it holds an untriaged entry, suggest `/triage` at the close. Finished docs are `/tidy`'s: where a finding names a doc in `doc/work/` that serves no open item, suggest `/tidy` there too.

**Scope** - the whole agenda, or only the goals the invocation names. With goals named, walk their items alone, look for missing work only within their objectives, and leave the order of goals as it is.

## 1. Start
Run `agent-dashboard status`. Where the command is missing (exit 127) or the directory is in no project (exit 4), there is no agenda to groom: say so in one line and stop.

Start the report with `--skill groom` and no subject, adding `--goal` where the invocation names one goal. Link every record the run makes to it with `--report`: closes, items, calls, and decisions. Then read:
- `agent-dashboard governance`, for the project's `Management` level, which decides how much the pass settles itself, as section 2 describes
- `agent-dashboard findings`, what the server finds wrong without judgment. A finding is a lead, not a verdict: its prose patterns also match honest prose, such as a sub-bullet that names a wait as background
- The newest groom reports, from `agent-dashboard report list --skill groom` and `report show`. Skip what their `Findings left` and `Answers` settle, unless the item changed since
- `agent-dashboard answers --all` and `items --all --kind decision`, so the pass asks nothing already answered or already waiting on the user
- `agent-dashboard goals`, `items --all`, and `item show` for each item as the walk reaches it

## 2. What the pass settles
Each change falls in one class, by how easily the user undoes it:
- **Standing** - what those two files already direct every session to do: close an item proven done or moot, with evidence; move a tag, a wait, a source, or a status out of the text into its field; give a never-asked decision its question; draft a missing goal objective; add an item for work the project plainly calls for, a due refine included
- **Cheap to reverse** - a judgment one command undoes: move an item, rewrite a headline, retype or split an item, convert a never-asked decision to research, rename a goal whose title is over the limit
- **The user's** - the order and merging of goals, a close or drop the evidence leaves open, what an ambiguous item means, and whether the project wants work nobody asked for. Put to the user at every level, as section 5 describes

The `Management` level decides the first two:

| Level | Standing | Cheap to reverse |
| --- | --- | --- |
| Autonomous, Delegated, or unset in a project with no governance doc | Make it | Make it. Record a retype, a split, a goal rename, or the move of an item the user placed as a call with `--domain Management` the moment it is made, and the rest without a record |
| Supervised | Make it | At a terminal, propose them all in one veto list, as `practices/dashboard/veto-lists.md` describes. A dashboard session makes none: it notes each in a status entry on its item, and lists a goal rename it would make under `Findings left` |
| None | Add one user task whose steps are the exact commands of every such change, in order | The same |

## 3. Walk the items
Take each open item in agenda order, from its `item show`:
1. **Reconcile** it as `Reconciling` classifies, against the repo, git history, `.agent/doc/`, `agent-dashboard outbox list`, and earlier reports. Close a resolved one with `item resolve`, and drop one made moot, such as by code that is gone or another item that covers it, with `item drop`, each with its evidence. Where an item stays unclear and the session that takes it would find out at once, log the evidence with `item status` and leave it open. Where only the user knows, it is a candidate question
2. **Fix the format** its findings and your reading show. Cut a headline over 100 characters, or one carrying more than its one point, to that point, moving the rest into sub-bullets. Move a tag out of a headline into the field it names. Turn a wait in prose into a blocker, first adding the blocking item where none exists, as `Kinds and blockers` describes, and a source in parentheses into a reference. Move a status sub-bullet into a status entry, dropping the sub-bullet. Leave honest prose a finding matched, and list it under `Findings left`
3. **Check its kind.** A user task an agent could do whole is retyped to work, or to research where it changes only the agenda and `.agent/doc/`. One an agent could do in part is split: the user task keeps the user's part, and the agent's part is a new item added after it. A user task whose effect an agent can confirm gets a `--check`. A user task the server made from a blocked note, as its status log says, becomes the decision or dated research item its wait is, where the wait is not a task of the user's. A work item that only looks into a question is retyped to research
4. **Give a never-asked decision its question** where its options can be laid out now, to the standard of section 5, whose rounds ask it first at a terminal. Where they still need research, retype it to research instead, keeping the items it blocks blocked by it
5. **Remove ambiguity** an autonomous agent could misread: a headline open to two readings, no clear point at which the item is done, or a link to a doc that no longer carries what it needs. Reword it where its references and the repo settle the meaning. Otherwise it is a candidate question

## 4. Look across the agenda
- **Gaps** - open work no item captures: what the body of a report submitted since the last groom names, a TODO left in a doc, and what the code, docs, or recent history imply. Add what the project plainly calls for. Work it may not want is a candidate question
- **Refines** - add the refine items the moments in `What to record` call for, a due mark in the findings included, widening an open refine item rather than adding a second. `practices/dashboard/earlier-reports.md` says how to tell whether an area changed since its last refine
- **Order** - move items so that blockers sit above what they block, work that shares code or verification sits together, and the rest follows importance, as `Order` describes. Item order is never a question to the user, beyond the veto list of a `Supervised` project
- **Goals** - draft a missing objective as `Goals` describes, and correct one that no longer matches its items, with `goal propose` where the user wrote or accepted it. Rename a goal whose title is over 100 characters. Move an item that serves another goal better. A goal that is not a milestone, as `Goals` defines one, and a goal order that works against the objectives are candidate questions
- **Stale goals** - a goal whose date has fallen well behind the rest, judged by the other goals' dates and the spacing of recent commits, never by the calendar, since a project can sit idle for months. Whether to keep its items is a candidate question
- **Mismanagement** - a goal that keeps gaining items while none resolve, work drifting from what the project is for, and items reworded rather than resolved. Fix the cause where one of the changes above does, and otherwise make it a candidate question. An open decision that much of the work waits on is asked already: name it in the close
- **Outbox** - a finding on an outbox file names an item, a goal, or an `.agent/` path in it, which its reader cannot follow. Rewrite the file to read cold, from `outbox get` and back with `outbox add` under the same name and goal, or leave it where the reference is meant, listing it under `Findings left`

## 5. Ask
Cut the candidates first, as the last paragraph of `## 2. Research` in `skills/consult/SKILL.md` directs: no question whose answer the evidence settles or would not change what is done.

Write each that is left under `Each question` in step 3 of that file and the layout of `practices/questionnaire.md`, for a user who remembers neither the item nor the code. Ask about the product or the work, never the bookkeeping: not "Close #14 Drop the legacy parser?" but "Does anyone still open save files from before version 2?", opening on what such a player sees today, then what you searched and found, with what each answer gains, costs, and does to the item. Name an item in words, its ID after.

Items share one question only where the same evidence and the same options fit them all, so that one answer settles every one, such as six goals that would all merge into the same milestone. List them in the elaboration, and let the user name exceptions in their own words.

Then, by where the pass runs:
- **A dashboard session**, as its brief says it is, or any session with nobody to answer - never interview, and never end the turn on a questionnaire. Raise each question as a decision of its own with `decision add`, as `Decisions` describes, its headline readable alone
- **A terminal session** - make every change that waits on no answer, then ask in chat in rounds, as step 3 of `/consult` describes, the veto list of a `Supervised` project included. End the turn on each round. When the answers come, write them under `Answers` in the report draft and apply them to the agenda before the next round, with a status entry quoting what the user typed on each item it leaves open. An answer to a decision already open also goes in `decision answer`. Once no round is left, raise as decisions only the questions the user deferred or passed over

A raised question needs something to carry its answer to the agenda:
- **About one open item** - block that item by the decision
- **About work the project may not want** - add the item, blocked by the decision, for a later session to work or drop
- **Anything else**, such as a goal merge - add a work item that applies the answer, blocked by the decision

## 6. Close
Close as `Closing a run` describes, the closes and the items above already linked. The body holds only what no record does, leaving out an empty section:

```
# Groom <project, or goals>

## Answers
- **<question>** - <the answer given in chat, and what it changed>
    - > <the user's words, verbatim, wherever they typed the answer rather than picked an option>

## Findings left
- #<id>, G<id>, or <outbox path> <the finding, as `findings` words it> - <why the prose stays>
```

In chat, report in a couple of lines how many items the pass closed, added, and changed and what it raised, since those changes are the whole of its work. Leave out the agenda's other counts unless the user's message mentions the agenda, as `Chat reports` in `practices/agenda.md` describes.
