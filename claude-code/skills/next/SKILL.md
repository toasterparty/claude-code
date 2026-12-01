---
name: next
description: Pick agenda work from a menu, then carry it out autonomously while the user steps away, clearing out items found already resolved on the way.
argument-hint: "[item IDs or section]"
disable-model-invocation: true
---

# Next

Expect an agenda that has fallen behind the repo, with items a commit already resolved or whose linked document is gone. Clearing those out on the way is part of the job, not a sign that something went wrong.

Read `practices/agenda.md` and `.agent/doc/index.md` before anything else. The agenda practice defines the item kinds, the tags, the sticky order, and the evidence that resolves an item, and every step below relies on it. Where the project has no agenda, or it holds no items, say so and stop.

The user is on hand only until the pick: with an argument the run starts at once, and with none, the menu step 2 asks is its only question, short of the pre-flight of an `/orchestrate` pick. After the pick, go unattended as `When the user is away` in `practices/decisions.md` describes, saying "going unattended", and follow it for every open question, because the user, on how `/next` runs: "always execute autonomously, never guided."

## 1. Walk the agenda
Walk sections top to bottom and items top to bottom within each, opening a split-out section's own file when the walk reaches it, and classify each item as `Reconciling` in `practices/agenda.md` describes: resolved, unclear, blocked, or open. Remove each resolved item with `resolve.sh`. Leave an unclear item in place for `/unblock`, and count it in the close. Skip a blocked item, along with the items `blocked by` it, except that a `User Decision` item's `Research:` sub-bullet is open work: answer it in the item's linked doc, or a new one under `.agent/doc/`, and replace the sub-bullet with a link to the findings, leaving the decision to the user.

How far the walk goes depends on the invocation:
- **No argument** - the whole agenda, because every item is a candidate for the menu step 2 asks
- **Item IDs** - those items alone, and the open ones are the pick
- **A section** - that section alone, until the first open item whose model tag matches the session's model, an untagged item counting as `Opus`, and that item is the pick. A walk that reaches the section's end without one picks the first open item it passed, because cheaper work left for a cheaper session saves tokens but no session should idle on it. Each later pick in the same run extends the walk the same way

A full reconciliation belongs to `/tidy`, not here.

## 2. Pick
With no argument, ask which work this session pursues, in a questionnaire under the questionnaire rule in `output-styles/concise-plus.md`.

Each option is one working session: an open item, or up to a couple of closely related items grouped, such as an item and the one it unblocks, or two that change the same code. Rank the options by model tag, as the section walk picks: work tagged for the session's model first, an untagged item counting as `Opus`, then work tagged for a cheaper model, each group in agenda order. Offer enough options for a real choice, rarely more than about eight, since the user can name any other item in their reply. The user picks one, or names several in their own words, to be worked in the order given.

Where the agenda holds a large set of related tasks, or a hard goal that takes a leap of faith, and the session runs on Opus or above, add an option to hand the session to `/orchestrate` with that objective, saying what it would cover. Its items appear in no other option, because an option never includes another. When the user picks it, invoke `/orchestrate` through the `Skill` tool with that objective, and follow it instead of the rest of this skill: its own pre-flight, report, and close take over.

## 3. Carry out a pick
Once the pick is known, start the report step 5 describes. The walk's removals touch only `.agent/`, which git ignores, so the commit the report records still names the tree the run inherited.

Route each item by what it asks for:
- **A plan not yet executed** - follow the execution rules in `practices/plans.md`
- **Code not yet refined** - invoke `/refine` through the `Skill` tool, passing the item's scope and `autonomous` mode, so it asks nothing
- **A plan or design not yet consulted** - blocked, since `/consult` needs the user and the user is away. Say so in the close
- **Anything else** - do the work directly

A skill invoked this way in this session updates the agenda for its own work. Do not repeat its updates.

Never make a user's decision on your own lean to unblock an item, even where you would recommend an answer. Work another thread instead: there are usually several, and progress there costs the user nothing to review. Where only part of an item depends on the open decision, carry out the part that does not, and narrow the item to what remains. Where the decision has no item of its own yet, add one tagged `User Decision` and tag the item `blocked by` it.

## 4. Size the run
Decide how much one session should take on, weighing the model, effort level, the risk of the work, the context already used, and token cost. After each item, take the next pick only where it fits comfortably in what remains. Stop at an item boundary rather than leave two items half done, because the user reviews the whole run as one unstaged diff. A section given with the invocation keeps yielding picks while the session has room. A run on item IDs or a menu answer ends once those are done.

An item too large for one session gets a slice that leaves the tree working. Narrow the item to the work that remains.

## 5. Close
Update the agenda as the practice directs, for each item resolved, narrowed, or added. That includes the item it calls for once code is feature-complete and not yet refined.

### Report
Every run writes a report under `practices/reports.md`, with `--skill next`, `mode: autonomous`, and a `--subject` naming the section where the invocation gave one, because the user reviews a run they did not watch after its chat is gone. A run that handed no work to a subagent (Explore does not count), decided nothing without asking, and left nothing untested writes `## Done` alone and archives its report at the close. Deleting it instead would free its sequence letter for the next run, and the reports would no longer list in run order.

A decision made without asking is a choice the work forced that no plan, doc, or answer settled, made in the spirit of the item: never a decision an item tags `User Decision`. Close the run as `Closing a run` in `practices/reports.md` describes. The items it opens are one review item shared by every agent-owned decision, as `practices/agenda.md` describes, one per group of other decisions the user would confirm or veto together, tagged `User Decision`, and one per group of untested work that would be exercised together, tagged `User Task` where only the user can exercise it. The body after the front matter is, with each agent-owned decision marked `(agent-owned)` after its title:

```
# Next <section, items, or agenda>

## Done
- #<id> <what landed, and the validation that passed>

## Decided without asking
1. **#<id> <decision>** - <what was chosen, why, and the alternative given up>

## Untested
- #<id> <what no check exercised, and what would exercise it>
```

### Chat
Close in chat in a couple of lines: what was done and where you deviated, and the agenda in counts as `Chat reports` in `practices/agenda.md` describes. The user often skips it, so anything a later session needs must already be in the diff, the agenda, or the report.
