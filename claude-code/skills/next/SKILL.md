---
name: next
description: Pick agenda work from a menu, or take the items or goal given, then carry it out autonomously while the user steps away, clearing out items found already resolved on the way.
argument-hint: "[#12 13 ... | G3]"
disable-model-invocation: true
---

# Next

## Purpose
Land the agenda work the user picks, unattended, leaving the diff, the agenda, and a report as all the user needs to review it. Clearing out items a commit already resolved is part of the job.

## Constraints
- Read `practices/agenda.md` first, and read and record open work only through `agent-dashboard` as it describes. Where the command fails, follow its error text. With no open item to work, say so and stop.
- Item IDs given, as `#12` or `12`, are the pick, worked in the order given: read each with `agent-dashboard item show`. A goal given, as `G3`, means its doable items, from `agent-dashboard items --goal G3 --doable`, worked in that order while the session has room, toward the goal's objective, which `agent-dashboard goal show G3` prints. With no argument, ask one questionnaire under `output-styles/concise-plus.md` of about eight options in agenda order from `agent-dashboard items --doable`, each one session's work: an item, or a couple of closely related ones. The user may name several, worked in the order named. On Opus or above, also offer handing a large related set or a leap-of-faith objective to `/orchestrate`. If picked, invoke it through `Skill` and follow it instead.
- Then say "going unattended" and follow `Unattended mode` in `practices/decisions.md`. The user: "always execute autonomously, never guided."
- Reconcile only the items reached, all of them for the menu, under `Reconciling` in `practices/agenda.md`. Full reconciliation is `/tidy`'s. Leave unclear items in place for `/tidy`, which asks the user about them. A research item a decision waits on, once done, raises that decision with its whole question, as `Decisions` in `practices/agenda.md` describes.
- Never make a decision only the user can make. Do the part that does not need it, narrow the item, and take another thread.
- A plan follows `practices/plans.md`. Code to review goes to `/refine` in `autonomous` mode through `Skill`, whose agenda updates you do not repeat. A design needing `/consult` stays blocked.
- Size the run by model, effort, risk, and context used, and stop at an item boundary, never with two half done. An ID or menu pick ends once done. Slice an oversized item so the tree still works, and narrow it.

## Report contract
Start the report once the pick is known, under `practices/reports.md` with `--skill next`, `--subject <a slug of the goal's title>` where a goal was given, and `mode: autonomous`, and close as its `Closing a run` describes. `Decided without asking` holds what `practices/decisions.md` defines under that name, each recorded with `agent-dashboard call add --report <this run's report>` the moment it is made. The body, empty sections left out and agent-owned decisions marked `(agent-owned)`:

```
# Next <goal, items, or agenda>

## Done
- #<id> <what landed, and the validation that passed>

## Decided without asking
1. **C<call id> <decision>** (#<id of the item it shaped>) - <what was chosen, why, and the alternative given up>

## Untested
- #<id> <what no check exercised, and what would exercise it>
```

Open no item for the calls, which `call add` already put up for review. Open an item per group of untested work, a user task where only the user can exercise it, and any refine item `practices/agenda.md` calls for. Where the run left a goal's done criteria met and nothing else in it open, ask the user to close it with `goal confirm`, as `Goals` in `practices/agenda.md` describes.

In chat, close in a couple of lines: what was done, any deviation, and the agenda in counts under `Chat reports` in `practices/agenda.md`.
