---
name: orchestrate
description: Drive a large objective through subagents while doing none of the work inline, by default all the agenda work that can go ahead without the user. Use when asked to orchestrate, as in "Orchestrate a session to address X" or "orchestrate an analysis of Y", or for an objective no single session could finish. Opus and above only.
argument-hint: "[objective]"
---

# Orchestrate

An orchestrator is a session that drives an objective through subagents and does none of the work itself. The user who invokes it answers one round of questions and steps away.

Only Opus and above orchestrate, because the orchestrator must be able to judge and correct every subagent below it. On a lower model, say so in one line and stop.

Read `practices/agenda.md`, `practices/decisions.md`, `practices/plans.md`, `practices/reports.md`, and `.agent/doc/index.md` before anything else: every section below relies on them.

## Objective
An objective given with the invocation is used as-is, and may be new work no agenda item names, such as an analysis. Without one, the objective is all the agenda work the run can do without the user, section by section in dependency order. Never narrow it to what you guess one run can finish, because the user, on sizing an orchestrated run: "be slightly more ambitious as I think agents underestimate what they can get done in a single opus orchestration session". A run that took one section as its objective was widened by the user mid-run, and went on to close 53 items with half its context to spare.

Start the report under `practices/reports.md`, with `--skill orchestrate`, and a `--subject` slug where the invocation named an objective.

Then walk the items the objective covers: every item for the default objective, and none where a named objective is new work. Open a split-out section's own file when the walk reaches it. Classify each item as `Reconciling` in `practices/agenda.md` describes, remove each resolved one with `resolve.sh`, and leave an unclear one in place. An item `blocked by` only items the run will finish, or `User Decision` items the pre-flight answers, joins the objective, to start once they land. Any other blocked item stays out, with the items `blocked by` it. The exception is a `User Decision` item's `Research:` sub-bullet, which is open work: a subagent answers it in the item's linked doc, or a new one under `.agent/doc/`, and you replace the sub-bullet with a link to the findings, leaving the decision to the user.

Where only part of an item waits on a `User Decision`, carry out the part that does not, and narrow the item to what remains.

## Pre-flight
Before the first delegation, while the user is still at the keyboard, ask one round over the whole objective. Read the items it covers and their linked documents, list every decision the work will plainly need that nothing written settles, and sort them as `practices/decisions.md` directs. Add the open `User Decision` items that block the most of the work the objective could reach, the default objective included, because an answer now lets that work join the run rather than wait for `/unblock`: pick as many as the round can carry without burying the decisions the work plainly needs. Hand the non-trivial decisions to one `/consult`, as its `Called by another skill` describes, then ask the rest in one questionnaire, under the questionnaire rule in `output-styles/concise-plus.md`. Record the answer to each `User Decision` item in the doc it governs and remove the item with `resolve.sh`. Where the list is empty, ask nothing and start.

Once the round is answered, or at once where nothing was asked, go unattended as `When the user is away` in `practices/decisions.md` describes, saying "going unattended", and follow it as `Open questions` below extends it. A user message mid-run that widens or redirects the objective ends unattended mode, so ask over the added work before the run resumes, then say "going unattended" again, because no pre-flight covered that work: in a run widened without asking, subagents chose sounds, motions, and layouts that the user's playtest then reversed.

## Delegating
Break the objective into delegations ordered by dependency, each with a plan written under `practices/plans.md`, and hand each to the cheapest worker that can be trusted with it:
- **Sonnet subagent** - work whose plan leaves no judgment open: exact files, steps, and verification
- **Opus subagent** - work that needs judgment: a design gap the plan cannot close in advance, a risky change to load-bearing code, a `/refine`, a review of another subagent's work

Schedule work that tracks a moving target, such as reference renders, fixtures recorded from the current output, or docs quoting coordinates, after the work that moves it lands: one run spent three delegations updating the same files while the camera and layout kept moving.

Do no work inline, however small, because the orchestrator's context is held in reserve for judging results and handling what its subagents did not expect. The orchestrator writes plans, reads diffs and findings, runs validation, and keeps the records.

Never delegate to a model above your own, ranked Fable above Opus above Sonnet, because a weaker model cannot be trusted to judge a stronger one's work. An agenda item tagged with a model, as `practices/agenda.md` describes, goes to a subagent on that model without re-judging, because a session at or above that level already judged it.

Subagents edit the working tree directly, never a worktree, whose branch and merge back would need git writes the rules forbid. Each file belongs to one running subagent, named in its plan. Where two must share a file, each changes it only by an Edit made right after a fresh Read, never by a whole-file replacement through Write, `cp`, or a shell `>`, because one subagent's whole-file copy once erased another's edit. Where most of the remaining work waits on one subagent's files, narrow that subagent's ownership so the rest can proceed.

Each plan also states, since a subagent never reads this skill:
- That it sorts its open questions as `When the user is away` in `practices/decisions.md` directs, and raises to the orchestrator what that does not settle
- That it runs builds and tests in the foreground, up to the Bash tool's 10-minute limit, and backgrounds only longer work, because a subagent that backgrounds a build and ends its turn wakes the orchestrator at full context: one run spent a fifth of its orchestrator's input on those wakes
- That its result lists the choices it made at its own discretion, the questions it raised, what it left untested, the follow-up work it found, and the agenda items to add and remove, as `practices/agenda.md` describes for a subagent

## Open questions
After the pre-flight, the orchestrator stands in for the user and makes each call the run meets itself, the questions its subagents raise included, choices the user would see or feel included. A call is a choice the work forced that no plan, doc, or answer settled, made in the spirit of the item it serves. Two kinds stay out: the decision of a `User Decision` item, which only the user makes, and a question that blocks. In a repo with an ownership doc, the stand-in covers the roles the user holds, as `practices/ownership.md` describes.

A question blocks only where its likeliest answer would contradict a written design or plan, or where a wrong guess would throw away most of the objective's work, because a run that halts at every gap makes little progress, and a finished prototype is cheaper to correct than a stalled one. Raise it as a `User Decision` item, with the work it holds `blocked by` it, and take another thread. Expect few, since the pre-flight asked what the work plainly needed.

Log every other call under the report's `Decided without asking` as it is made, so the user can review what the run powered through. Hand each call back to the subagent that raised it, continuing it with its context through `SendMessage`, or else in a new delegation whose plan carries the answer.

## Verifying
Verify each delegation before anything builds on it: read its diff or findings, the evidence its result cites, and any screenshot or render it produced. Run the project's full validation yourself whenever something has landed since the last run and no subagent is building, rather than rerunning each delegation's checks, because a rerun per delegation competes with the builds running beside it, and one large run skipped every such rerun without a defect tracing to the gap. Before the close, wherever a subagent touched source, run `git status --short` and the full validation once more, because a subagent can leave scratch edits behind.

Once relayed, a subagent's claim is the orchestrator's claim: a "never happens", "clean", or "verified" in the close states the search it covered, such as the inputs, cases, or files checked, because a claim wider than its search once reached the user as a premise. A delegation that fails gets one retry with a corrected plan, then goes to an Opus subagent.

## Refining
When to refine is a judgment call, in the user's words:

> I'm looking for a middle ground between "between every iteration" and "full agenda completion". ideally be pragmatic considering risk, refinement value, when is it a good time to refactor, etc. It is a judment call not a codable rule.

Weigh:
- **Timing** - an area is ready once the run's feature work on it is done and nothing queued will rewrite it. A refine of code still changing is redone: one run refined its server twice and its core twice, each time before more feature work landed on it
- **Risk** - a risky build about to lean on an area is a reason to refine that area first
- **Value** - a large body of new code, or code later work will copy, gains the most. A small fix gains too little to refine on its own

Never refine beside feature work on the same files, because the refine's baseline moves under it. At the close, an area left feature-complete and unrefined gets its refine where room remains, and otherwise the refine item `practices/agenda.md` calls for.

Hand each refine to an Opus subagent that invokes `/refine` in `autonomous` mode, its plan saying an orchestrator dispatched it, so it returns its raised items as `/refine` step 6 describes. Decide them under `Open questions`, taste proposals included, and resume it with `SendMessage` to implement the answers. Log the agent-owned decisions it returns with them as agent-owned calls of your own, so the run's one review item covers them.

## Updates
The user prefers less clutter to explicit updates. A turn that a subagent's notification wakes, and that changes nothing the user would act on, such as an interim result while others still run, ends without text. Where the harness asks for a status, post one line only if something landed or started since the last one, naming it, and otherwise no text.

Where the queue waits on one subagent that has been silent far longer than its work should take, check the modification time of its transcript or output file, never the content, which would pull the transcript into your context, and post one line if it looks stuck. A subagent once sat four hours on a permission prompt while everything left waited on it, and nothing reached the orchestrator.

## Stopping
Stop only when the objective is met, when every remaining thread waits on a blocked question or an action only the user can take, or when the usage limit or the context left can no longer carry another delegation through verification. Finishing one body of work is no reason to stop: under the default objective, the run moves on to the next section.

## Report
Keep the report closable at every turn, because the user, not the stop rule, usually ends a long run: add each `Done` line as its item lands, each call under `Decided without asking` as it is made, and each blocked question as it is raised, and carry out each subagent result's agenda items as it arrives. A message from the user that ends the run gets the close below before anything else.

The body after the front matter is, with each agent-owned call, as `practices/decisions.md` defines one, marked `(agent-owned)` after its title:

```
# Orchestrate <objective, or agenda>

## Done
- #<id> <what landed, and the validation that passed>

## Decided without asking
1. **#<id> <decision>** - <what was chosen, why, and the alternative given up>

## Blocked
- #<id> <the question, why it blocks, and the work it holds>

## Untested
- #<id> <what no check exercised, and what would exercise it>
```

## Close
Close the run as `Closing a run` in `practices/reports.md` describes. It opens:
- One review item shared by every agent-owned call, as `practices/agenda.md` describes
- One item per group of other calls the user would confirm or veto together, tagged `User Decision`
- One item per group of untested work that would be exercised together, tagged `User Task` where only the user can exercise it
- The refine items `Refining` leaves

Its `opened` also lists the items raised for blocked questions during the run.

Then close in chat in a couple of lines: what the run finished against its objective, the agenda in counts as `Chat reports` in `practices/agenda.md` describes, and the report's path.
