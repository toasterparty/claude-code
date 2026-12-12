---
name: orchestrate
description: Drive a large objective through subagents while doing none of the work inline, by default all the agenda work that can go ahead without the user. Use when asked to orchestrate, as in "Orchestrate a session to address X" or "orchestrate an analysis of Y", or for an objective no single session could finish. Opus and above only.
argument-hint: "[objective, or G<n> \"<goal title>\" with an objective]"
---

# Orchestrate

An orchestrator is a session that drives an objective through subagents and does none of the work itself. The user who invokes it steps away, and answers the run's questions on the dashboard as it goes.

Only Opus and above orchestrate, because the orchestrator must be able to judge and correct every subagent below it. On a lower model, say so in one line and stop.

Read `practices/agenda.md`, `practices/decisions.md`, `practices/plans.md`, and `practices/reports.md` before anything else: every section below relies on them. Then check for the dashboard, as `Record verbs` in `practices/agenda.md` describes, and where there is none, read `Without the dashboard` at the end of this skill too.

## Objective
An objective given with the invocation is used as-is, and may be new work no agenda item names, such as an analysis. Where it names a goal as `G<n> "<title>"`, as in the dashboard's `the open work of G3 "Hook refactor"`, followed by any words the user added, read that goal through `agent-dashboard goal show G3` and `agent-dashboard items --goal G3`: its open items are the run's objective, aimed at the goal's own objective and steered by the added words. Without an objective, it is all the agenda work the run can do without the user, from `agent-dashboard items --all`, goal by goal in dependency order. Never narrow it to what you guess one run can finish, because the user, on sizing an orchestrated run: "be slightly more ambitious as I think agents underestimate what they can get done in a single opus orchestration session". A run that took one agenda section as its objective was widened by the user mid-run, and went on to close 53 items with half its context to spare.

Start the report under `practices/reports.md`, with `--skill orchestrate`, and a `--subject` slug where the invocation named an objective: the goal title's for a named goal. Fill it as the run goes, as `Report` below describes.

The items the objective covers are every item for the default objective, the goal's for a named goal, and none where a named objective is new work. Before delegating an item, check that item alone against the repo, as `Reconciling` in `practices/agenda.md` describes, closing it with `agent-dashboard item resolve`, linking the report, where it is already resolved. An item blocked only by items the run will finish joins the objective, to start once they land, and an item blocked by a decision joins it once the user's answer lands, as `Pre-flight` describes. Any other blocked item stays out, with the items blocked by it. Research items, `--kind research`, go first, since their answers may raise decisions the building would otherwise guess at, and each runs read-only, as `What to record` in `practices/agenda.md` describes, as does the check of a user task marked `verifying`. A research item a decision waits on is open work like any other: a subagent answers it in the item's linked doc, or a new one under `.agent/doc/`, and you then raise the decision with its whole question, as `Decisions` in `practices/agenda.md` describes, leaving it to the user. Where that subagent runs a cheaper model than yours, its plan also has it draft the question, as `practices/question-drafting.md` describes.

Where only part of an item waits on a decision, carry out the part that does not, and narrow the item to what remains with `agent-dashboard item edit`.

## Pre-flight
Before the first delegation, find every question the run will need answered, because a question met mid-run either stalls its work or gets a guess the user may reverse. The user, on orchestrated runs: "The ideal orchstration has has all the answers it needs before it starts. If there is too much unresolved for a project/goal, the dashboard's state should somehow convey to me that an orchestrated session is inadvisable as it may head down the wrong direction (e.g. the count of unresolved decisions and user actions far outweighing the doable work is one signal)".

Read the items the objective covers and the documents they reference, list every decision the work will plainly need that nothing written settles, and sort them as `practices/decisions.md` directs. Hand the non-trivial decisions to one `/consult` in chat, as its `Called by another skill` describes, because its interview is a true conversation. Record each answer word for word in the doc it governs, and for an open dashboard decision with `agent-dashboard decision answer <id> --text "<the user's words>"`, which closes it and frees the items it blocked. Raise each plain decision left for the user as a dashboard decision, as `Decisions` in `practices/agenda.md` describes, linking the report, and block the items it holds. Ask none of the plain ones in chat, as `practices/decisions.md` directs for a project on the dashboard.

Then check whether the objective is ready to orchestrate. Count the open decisions and user tasks that block the objective's work, the ones just raised included, against the work doable now, from `agent-dashboard goals` for a named goal or `items --doable` over the objective's items. Open research and user tasks awaiting a check count apart, as work to do before the building, since what they find may raise decisions: the dashboard's readiness line then reads `Research first`. Where what waits on the user outweighs the doable work, or blocks the work the objective is mainly about, the run would likely head the wrong way: say so with the counts, name the decisions that block the most work, and end the turn on the one-line question whether to start anyway on the doable work. Otherwise give the counts in one line, naming the decisions that block the most work so the user can answer them on the dashboard while the run goes, then go unattended as `Unattended mode` in `practices/decisions.md` describes, saying "going unattended", and start at once on the work no decision blocks. Follow unattended mode as `Open questions` below extends it.

Between delegations, read `agent-dashboard answers --since <the run's start date>`. An answer closes its decision and frees the items it blocked, which join the objective. Record each answer word for word in the doc it governs, and carry it into the plans of the work it frees.

A user message mid-run that widens or redirects the objective ends unattended mode, so raise the questions the added work needs as above before that work starts, then say "going unattended" again, because nothing covered that work before: in a run widened without asking, subagents chose sounds, motions, and layouts that the user's playtest then reversed.

## Delegating
Break the objective into delegations ordered by dependency, each with a plan written under `practices/plans.md`, and hand each to the cheapest worker that can be trusted with it:
- **Sonnet subagent** - work whose plan leaves no judgment open: exact files, steps, and verification
- **Opus subagent** - work that needs judgment: a design gap the plan cannot close in advance, a risky change to load-bearing code, a `/refine`, a review of another subagent's work

Schedule work that tracks a moving target, such as reference renders, fixtures recorded from the current output, or docs quoting coordinates, after the work that moves it lands: one run spent three delegations updating the same files while the camera and layout kept moving.

Do no work inline, however small, because the orchestrator's context is held in reserve for judging results and handling what its subagents did not expect. The orchestrator writes plans, reads diffs and findings, runs validation, and keeps the records.

Never delegate to a model above your own, ranked Fable above Opus above Sonnet, because a weaker model cannot be trusted to judge a stronger one's work.

Subagents edit the working tree directly, never a worktree, whose branch and merge back would need git writes the rules forbid. Each file belongs to one running subagent, named in its plan. Where two must share a file, each changes it only by an Edit made right after a fresh Read, never by a whole-file replacement through Write, `cp`, or a shell `>`, because one subagent's whole-file copy once erased another's edit. Where most of the remaining work waits on one subagent's files, narrow that subagent's ownership so the rest can proceed.

Each plan also states, since a subagent never reads this skill:
- That it sorts its open questions as `Unattended mode` in `practices/decisions.md` directs, and raises to the orchestrator what that does not settle
- That it runs builds and tests in the foreground, up to the Bash tool's 10-minute limit, and backgrounds only longer work, because a subagent that backgrounds a build and ends its turn wakes the orchestrator at full context: one run spent a fifth of its orchestrator's input on those wakes
- Which agenda items it adds and closes itself, each with the report linked where it writes one, as `practices/agenda.md` describes for a subagent, so two subagents never close the same item
- That it settles routine choices itself without a record, and records as a call, with `agent-dashboard call add --report <the run's report>` as it makes it, only a choice the user could observe and might plausibly veto, as `Decided without asking` in `practices/decisions.md` and `Calls` in `practices/agenda.md` describe
- That its result lists those choices by call ID, the questions it raised, what it left untested, the follow-up work it found, and the items it added and closed

## Open questions
After the pre-flight, the orchestrator stands in for the user and settles itself every choice the run meets short of a question that blocks, the questions its subagents raise included, even one the user would see or feel. In a repo with a governance doc, as `practices/governance.md` describes, the stand-in skips its `None` and `Supervised` domains, whose judgments stay with a human, and raises their questions as decisions instead.

A question blocks only where its likeliest answer would contradict a written design or plan, or where a wrong guess would throw away most of the objective's work, because a run that halts at every gap makes little progress, and a finished prototype is cheaper to correct than a stalled one. Raise it as a decision, as `Decisions` in `practices/agenda.md` describes, linking the report, mark the work it holds blocked by it, and take another thread. Expect few, since the pre-flight raised what the work plainly needed.

Settle every other choice yourself, and record as a call only one the user could observe and might plausibly veto, the moment it is made, with `agent-dashboard call add --report <the run's report>`, as `Calls` in `practices/agenda.md` describes. It lists the call under the report's `Decided without asking`, so the user can review what the run powered through, accepting or vetoing each call in the `Calls` tab. A routine choice gets no record, as `Decided without asking` in `practices/decisions.md` describes: a run that recorded every choice its subagents returned once left the user 144 calls to review. Hand each choice back to the subagent that raised it, continuing it with its context through `SendMessage`, or else in a new delegation whose plan carries the answer.

## Verifying
Verify each delegation before anything builds on it: read its diff or findings, the evidence its result cites, and any screenshot or render it produced. Run the project's full validation yourself whenever something has landed since the last run and no subagent is building, rather than rerunning each delegation's checks, because a rerun per delegation competes with the builds running beside it, and one large run skipped every such rerun without a defect tracing to the gap. Before the close, wherever a subagent touched source, run `git status --short` and the full validation once more, because a subagent can leave scratch edits behind.

Once relayed, a subagent's claim is the orchestrator's claim: a "never happens", "clean", or "verified" in the close states the search it covered, such as the inputs, cases, or files checked, because a claim wider than its search once reached the user as a premise. A delegation that fails gets one retry with a corrected plan, then goes to an Opus subagent.

## Refining
When to refine is a judgment call, made at the moments `What to record` in `practices/agenda.md` names, in the user's words:

> I'm looking for a middle ground between "between every iteration" and "full agenda completion". ideally be pragmatic considering risk, refinement value, when is it a good time to refactor, etc. It is a judment call not a codable rule.

Weigh:
- **Timing** - an area is ready once the run's feature work on it is done and nothing queued will rewrite it. A refine of code still changing is redone: one run refined its server twice and its core twice, each time before more feature work landed on it
- **Risk** - a risky build about to lean on an area is a reason to refine that area first
- **Value** - a large body of new code, or code later work will copy, gains the most. A small fix gains too little to refine on its own

A refine item already in the objective is that judgment made: run it in agenda order rather than weighing it again, because the user drops by hand any refine they judge not worth it.

Never refine beside feature work on the same files, because the refine's baseline moves under it. At the close, an area left feature-complete and unrefined gets its refine where room remains, and otherwise the refine item `practices/agenda.md` calls for.

Hand each refine to an Opus subagent that invokes `/refine` in `autonomous` mode, its plan saying an orchestrator dispatched it, so it returns its raised items as `/refine` step 6 describes. Decide them under `Open questions`, taste proposals included, and resume it with `SendMessage` to implement the answers. It records its own agent-owned decisions as calls under its own report, as `/refine` describes, and returns their IDs with the raised items.

## Updates
The user prefers less clutter to explicit updates. A turn that a subagent's notification wakes, and that changes nothing the user would act on, such as an interim result while others still run, ends without text. Where the harness asks for a status, post one line only if something landed or started since the last one, naming it, and otherwise no text.

Where the queue waits on one subagent that has been silent far longer than its work should take, check the modification time of its transcript or output file, never the content, which would pull the transcript into your context, and post one line if it looks stuck. A subagent once sat four hours on a permission prompt while everything left waited on it, and nothing reached the orchestrator.

## Stopping
Stop only when the objective is met, when every remaining thread waits on a blocked question or an action only the user can take and `agent-dashboard answers` shows no answer the run has not taken up, or when the usage limit or the context left can no longer carry another delegation through verification. Finishing one body of work is no reason to stop: under the default objective, the run moves on to the next goal.

## Report
Keep the report closable at every turn, because the user, not the stop rule, usually ends a long run. The server renders its `Done`, `Decided without asking`, `Blocked`, and `Untested` sections from the records linked to it, as `Body` in `practices/reports.md` describes, so link each as it happens: close each item with `--report` as it lands, its evidence naming the validation that passed, record each call `Open questions` keeps with `call add --report`, and raise each blocked question with `--report`, blocking the work it holds. Check each subagent result's agenda items as it arrives, raising as decisions only the questions in it that `Open questions` finds blocking. A message from the user that ends the run gets the close below before anything else.

The body after the front matter holds only what no record carries, such as a deviation from the objective or why the run stopped:

```
# Orchestrate <objective, or agenda>
```

## Close
Close the run as `Closing a run` in `practices/reports.md` describes. Its calls need no item, since `call add` put each in the `Calls` tab for review as it was made. It opens:
- One item per group of untested work that would be exercised together, added with `--untested` and stating what no check exercised and what would exercise it, a user task where only the user can exercise it
- The refine items `Refining` leaves
- A `goal confirm` for each goal the run left with its done criteria met and nothing else open, as `Goals` in `practices/agenda.md` describes

The decisions raised for blocked questions during the run, each linked as it was raised, count among the items it opened. Above Opus, where the close raises a batch of decisions the size `practices/question-drafting.md` sets, have their questions drafted as it describes, pointing the brief at the report's lines.

Then close in chat in a couple of lines: what the run finished against its objective and the report's name, mentioning the agenda only as `Chat reports` in `practices/agenda.md` allows.

## Without the dashboard
In a project with no dashboard, the run records as `Without the dashboard` in `practices/agenda.md` describes, and the steps above change where they lean on the agenda:
- **Objective** - with no agenda to default to, an invocation without an objective asks for one in a one-line question. The run has no items to check: its work is what the objective names
- **Report** - with no records to render them, the file writes the sections itself, as laid out below, adding a line to each as it happens
- **Pre-flight** - the user is at the keyboard, so ask every question the run will need in chat before the first delegation: the non-trivial ones through one `/consult`, then the plain ones in one questionnaire. Skip the readiness count, since every question was put to the user, and go unattended once they answer. No answers arrive between delegations, except in a message from the user
- **Delegating** - each plan has the subagent list its calls and the open work it finds in its result rather than record them through `agent-dashboard`, and has a dispatched `/refine` name its own report file, which the run's `Done` line for it names too
- **Open questions** - a blocking question goes whole under the report's `Blocked`, and the work it holds under `Open work`
- **Close** - what the dashboard close opens goes under `Open work` instead, and a `goal confirm` has no counterpart, since no goal exists

The report file's body, with each call on an agent-owned decision, as `practices/decisions.md` defines one, marked `(agent-owned)` after its title:

```
# Orchestrate <objective>

## Done
- <what landed, and the validation that passed>

## Decided without asking
1. **<decision>** - <what was chosen, why, and the alternative given up>

## Blocked
- <the question, why it blocks, and the work it holds>

## Untested
- <what no check exercised, and what would exercise it>
```
