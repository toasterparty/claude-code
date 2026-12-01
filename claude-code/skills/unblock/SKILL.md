---
name: unblock
description: Unblock this project's agenda with the user on hand - put to them the decisions it waits on, walk them through the tasks only they can do, and settle unclear items, clearing out items found already resolved on the way.
argument-hint: "[section]"
disable-model-invocation: true
---

# Unblock

The user has time to make the decisions and carry out the tasks the agenda waits on, and each answer frees work the next `/next` run can take. Every session runs the same walk and asks in the same format, so the user always knows what comes next and how to answer it.

Read `practices/agenda.md`, `practices/decisions.md`, and `.agent/doc/index.md` before anything else. Where the project has no agenda, or it holds no items, say so and stop.

Ask every question in a questionnaire, under the questionnaire rule in `output-styles/concise-plus.md`.

## 1. Walk the agenda
Walk the whole agenda, or only the section given with the invocation: sections top to bottom and items top to bottom within each, opening a split-out section's own file when the walk reaches it. Classify each item as `Reconciling` in `practices/agenda.md` describes, remove each resolved one with `resolve.sh`, and collect:
- **Decisions** - each `User Decision` item, and each choice an earlier run made without asking that an item or its linked report puts up for review. Leave out the review items shared by agent-owned decisions or by an autonomous `/refine`'s taste proposals: the user vetoes or takes them up from their report when they choose to, and nothing waits on them
- **Tasks** - each `User Task` item
- **Unclear items** - each item the walk classifies unclear

Rank the decisions by how much work each blocks, counting the items `blocked by` it and the items those block in turn, with agenda order breaking ties. The walk's order is the decisions, then the tasks, then the unclear items.

## 2. Ask
Hand every non-trivial decision, as `practices/decisions.md` defines it, to one `/consult`, as its `Called by another skill` describes, its subject naming each decision's item ID and linked document in rank order, so the decisions share one round of research.

Then ask the rest in one questionnaire, in the walk's order and numbered straight through, so the user can answer everything in one reply and defer what they cannot settle now:
- A decision gives just enough context for a user who may not remember the item, drawn from its linked document, and each option states what it leads to
- A task gives the exact steps: commands to run, where to look, and the result that counts as done
- An unclear item gives the evidence found, and asks whether the item is done

Ask any follow-up an answer raises in one more questionnaire, after recording the rest.

## 3. Record
Record each decision, from the consult or the questionnaire, in the doc it governs, or where none exists as a sub-bullet on the item it unblocks, never in an `inbox/` asset. Quote word for word whatever the user typed rather than picked. Then narrow the item, or remove it with `resolve.sh`, which clears the `blocked by` tags it releases.

Verify each task the user reports done against evidence you can check yourself where one exists, such as a CI run, a file, or a log, then remove the item. A task the user cannot do now stays, with anything learned added as a sub-bullet.

Remove an unclear item the user confirms done, with their answer as the evidence. One still open stays, narrowed where the answer narrows it.

A `drop` answer removes its item with `--status dropped`. A deferred or unmentioned question leaves its item as it was.

## 4. Close
Close in chat in a couple of lines, with the agenda in counts as `Chat reports` in `practices/agenda.md` describes: items removed and added, the items this session unblocked, which the next `/next` run can take, and the decisions and tasks still waiting on the user.
