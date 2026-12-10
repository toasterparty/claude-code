---
name: next
description: Work the items or goal given, or else the top goal's doable items, autonomously while the user steps away, clearing out items found already resolved on the way.
argument-hint: "[research] [#12 13 ... | G3]"
disable-model-invocation: true
---

# Next

## Purpose
Land the agenda work the user picks, unattended, leaving the diff, the agenda, and a report as all the user needs to review it. Clearing out items a commit already resolved is part of the job.

## Constraints
- Read `practices/agenda.md` first, and read and record open work only through `agent-dashboard` as it describes. Where the command fails, follow its error text. With no open item to work, say so and stop.
- Item IDs given, as `#12` or `12`, are the pick, worked in the order given: read each with `agent-dashboard item show`. A goal given, as `G3`, means its doable items, from `agent-dashboard items --goal G3 --doable`, worked in that order while the session has room, toward the goal's objective, which `agent-dashboard goal show G3` prints. With no argument, take the first goal in `agent-dashboard goals` that holds doable work and work it as a goal given. A leading `research`, as `research G3` or `research #12 #14`, picks research only: a goal given then means its doable research, from `agent-dashboard items --goal G3 --kind research --doable`. Work research read-only, as `What to record` in `practices/agenda.md` describes: its output goes to the agenda and `.agent/doc/`, never to a tracked file, and a change it finds needed becomes an item. An item picked by ID is worked as its kind directs, so a research item is read-only there too. Ask nothing about what to work: the user picks other work through the item and goal actions on the dashboard's pages, which pass it as the argument.
- Then say "going unattended" and follow `Unattended mode` in `practices/decisions.md`. The user: "always execute autonomously, never guided."
- Before starting an item, check that item alone against the repo, as `Reconciling` in `practices/agenda.md` classifies one: close it with `item resolve` where it is already resolved, and leave it in place where it is unclear. Check no other item, because walking the agenda is the agenda upkeep pass `/groom`'s. A research item a decision waits on, once done, raises that decision with its whole question, as `Decisions` in `practices/agenda.md` describes.
- Never make a decision only the user can make. Do the part that does not need it, narrow the item, and take another thread.
- A plan follows `practices/plans.md`. Code to review goes to `/refine` in `autonomous` mode through `Skill`, whose agenda updates you do not repeat. A design needing `/consult` stays blocked.
- Size the run by model, effort, risk, and context used, and stop at an item boundary, never with two half done. An ID pick ends once done. Slice an oversized item so the tree still works, and narrow it.

## Report contract
Start the report once the pick is known, under `practices/reports.md` with `--skill next`, `--subject <a slug of the goal's title>` where it works a goal, and `mode: autonomous`, and close as its `Closing a run` describes. The server renders the report's `Done`, `Decided without asking`, `Blocked`, and `Untested` sections from the records linked to it, as `Body` in `practices/reports.md` describes, so link each as it happens: close each item with `--report <this run's report>` and evidence naming the validation that passed, and record each decision made without asking, as `practices/decisions.md` defines one, with `agent-dashboard call add --report <this run's report>` the moment it is made. The body holds only what no record carries, such as a deviation or why the run stopped:

```
# Next <goal, items, or agenda>
```

Open no item for the calls, which `call add` already put up for review. Open an item per group of untested work with `--untested`, stating what no check exercised and what would exercise it, a user task where only the user can exercise it, and any refine item `practices/agenda.md` calls for. Where the run left a goal's done criteria met and nothing else in it open, ask the user to close it with `goal confirm`, as `Goals` in `practices/agenda.md` describes.

In chat, close in a couple of lines: what was done, any deviation, and the agenda in counts under `Chat reports` in `practices/agenda.md`.
