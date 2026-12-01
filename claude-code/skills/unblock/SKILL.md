---
name: unblock
description: Unblock this project's agenda with the user on hand - list the actions only they can take, put to them the decisions it waits on, and settle unclear items, clearing out items found already resolved on the way.
argument-hint: "[actions|decisions]"
disable-model-invocation: true
---

# Unblock

The user has time to make the decisions and carry out the actions the agenda waits on, and each answer frees work the next `/next` run can take. Every session runs the same walk and asks in the same format, so the user always knows what comes next and how to answer it.

Read `practices/agenda.md`, `practices/decisions.md`, and `.agent/doc/index.md` before anything else. Where the project has no agenda, or it holds no items, say so and stop.

The argument picks what to put to the user, and with none the session covers both:
- `actions` - the `User Task` items only
- `decisions` - the decisions and the unclear items, since both are answered as questions

## 1. Walk the agenda
Walk the whole agenda: sections top to bottom and items top to bottom within each, opening a split-out section's own file when the walk reaches it. Classify each item as `Reconciling` in `practices/agenda.md` describes, remove each resolved one with `resolve.sh`, and collect:
- **Decisions** - each `User Decision` item, and each choice an earlier run made without asking that an item or its linked report puts up for review. Leave out the review items shared by agent-owned decisions or by an autonomous `/refine`'s taste proposals: the user vetoes or takes them up from their report when they choose to, and nothing waits on them
- **Actions** - each `User Task` item
- **Unclear items** - each item the walk classifies unclear

Rank the decisions and the actions by how much work each blocks, counting the items `blocked by` it and the items those block in turn, with agenda order breaking ties. The questions run in the order decisions, then unclear items.

## 2. Ask
Ask at most 8 questions in a round, the highest-ranked first, so a user with time for only part of a round still settles what matters most. Leave the rest for the next round, asked after recording this one's answers, and say in one line how many remain.

Hand every non-trivial decision in the round, as `practices/decisions.md` defines it, to one `/consult`, as its `Called by another skill` describes, its subject naming each decision's item ID and linked document in rank order and asking it to hold each of its rounds to 8 questions, so the decisions share one round of research.

Then put the rest in one reply, in this order:
1. **Actions** - a plain list, never questionnaire questions, labeled `A1`, `A2`, `A3`, ... in rank order, each label followed by its agenda item ID so the label still maps to an item after a `/clear`. Each gives the exact steps: commands to run, where to look, and the result that counts as done. The user reports on them in their own words, as in "I did A1 and A2. I'm waiting on X for A4." List every action: the 8-question limit does not apply, since the user takes up only the ones they have time for
2. **Questionnaire** - the remaining questions, numbered straight through, under the questionnaire rule in `output-styles/concise-plus.md`. A decision gives just enough context for a user who may not remember the item, drawn from its linked document, and each option states what it leads to. An unclear item gives the evidence found, and asks whether the item is done

Ask any follow-up an answer raises in the next round, ranked with the questions still waiting.

## 3. Record
Record each decision, from the consult or the questionnaire, in the doc it governs, or where none exists as a sub-bullet on the item it unblocks, never in an `inbox/` asset. Quote word for word whatever the user typed rather than picked. Then narrow the item, or remove it with `resolve.sh`, which clears the `blocked by` tags it releases.

Verify each action the user reports done against evidence you can check yourself where one exists, such as a CI run, a file, or a log, then remove the item. An action the user is waiting on, or cannot take now, stays, with what it waits on and anything else learned added as a sub-bullet, quoting the user.

Remove an unclear item the user confirms done, with their answer as the evidence. One still open stays, narrowed where the answer narrows it.

A `drop` answer removes its item with `--status dropped`. A deferred or unmentioned question or action leaves its item as it was.

## 4. Close
Close in chat in a couple of lines, with the agenda in counts as `Chat reports` in `practices/agenda.md` describes: items removed and added, the items this session unblocked, which the next `/next` run can take, and the decisions and actions still waiting on the user.
