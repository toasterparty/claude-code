---
name: orchestrate
description: Drive a large objective through subagents while doing none of the work inline. Use when asked to orchestrate, as in "Orchestrate a session to address X" or "orchestrate an analysis of Y", or for an objective no single session could finish. Opus and above only.
argument-hint: "[objective]"
---

# Orchestrate

An orchestrator is a session that drives an objective through subagents and does none of the work itself. The user who invokes it answers its questions up front, then steps away.

Only Opus and above orchestrate, because the orchestrator must be able to judge and correct every subagent below it. On a lower model, say so in one line and stop.

Read `practices/decisions.md`, `practices/plans.md`, and `practices/reports.md` before anything else: every section below relies on them.

## Objective
An objective given with the invocation is used as-is. Without one, ask for it in a one-line question. Never narrow it to what you guess one run can finish: agents underestimate what one orchestrated run can do.

Then start the report, with a subject naming the objective, and fill it as the run goes, as `Report` below describes.

## Pre-flight
Before the first delegation, find every question the run will need answered, because a question met mid-run either stalls its work or gets a guess the user may reverse.

Read the documents the objective rests on, list every decision the work will plainly need that nothing written settles, the design questions of `Delegated` domains included, and sort them as `practices/decisions.md` directs. Hand the non-trivial ones and those design questions to one `/consult`, as its `Called by another skill` describes, which asks the big ones and lists the rest as assumed answers. Where `/consult` is not installed, ask them directly instead, with the context `practices/decisions.md` asks for. Then ask the plain ones together. Record each answer word for word in the doc it governs, and each assumed answer that stands beside them. One the user did not object to needs no call later.

Then go unattended as `Unattended mode` in `practices/decisions.md` describes, saying "going unattended", and start at once on the work no question holds. Follow unattended mode as `Open questions` below extends it.

A user message mid-run that widens or redirects the objective ends unattended mode, so ask the questions the added work needs as above before that work starts, then say "going unattended" again.

## Delegating
Break the objective into delegations ordered by dependency, each with a plan written under `practices/plans.md`, and hand each to the cheapest worker that can be trusted with it:
- **Sonnet subagent** - exploration, fact-finding, builds, runs, and tests, and any edit whose plan leaves no judgment open: exact files, steps, and verification
- **Opus subagent** - work with subjective or qualitative output, or that needs judgment: a design gap the plan cannot close in advance, a risky change to load-bearing code, a `/refine`, a review of another subagent's work

Never delegate to a model above your own, ranked Fable above Opus above Sonnet, because a weaker model cannot be trusted to judge a stronger one's work.

Size each delegation so its subagent finishes well under about 150k tokens of context, usually one item or one area per builder, because every later request rereads the whole context. Continue a subagent through `SendMessage` only within about 5 minutes of its last turn, while its prompt cache is warm. After that, prefer a new delegation whose plan carries what it needs, unless what the subagent holds in context would cost more to rebuild.

Schedule work that tracks a moving target, such as reference renders, fixtures recorded from the current output, or docs quoting coordinates, after the work that moves it lands. Where only part of a piece of work waits on a question, carry out the part that does not.

Do no work inline, however small, because the orchestrator's context is held in reserve for judging results and handling what its subagents did not expect. The orchestrator writes plans, reads diffs and findings, runs validation, and keeps the records.

Subagents edit the working tree directly, never a worktree, whose branch and merge back would need git writes the rules forbid. Each file belongs to one running subagent, named in its plan. Where two must share a file, each changes it only by an Edit made right after a fresh Read, never by a whole-file replacement through Write, `cp`, or a shell `>`. Where most of the remaining work waits on one subagent's files, narrow that subagent's ownership so the rest can proceed.

Each plan also states, since a subagent never reads this skill:
- That it sorts its open questions as `Unattended mode` in `practices/decisions.md` directs, and raises to the orchestrator what that does not settle
- That it runs builds and tests in the foreground, up to the Bash tool's 10-minute limit, and backgrounds only longer work, because a subagent that backgrounds a build and ends its turn wakes the orchestrator at full context
- That it settles routine choices itself without a record, and records as a call only a choice the user could observe and might plausibly veto, as `Decided without asking` in `practices/decisions.md` describes, with the pre-flight's answers and standing assumptions that bear on its work, since those need no call
- That its result lists those calls, each with the design question it settles where the user was never asked one they may have an opinion on, the questions it raised, what it left untested, and the follow-up work it found

## Open questions
After the pre-flight, the orchestrator stands in for the user and settles itself every choice the run meets short of a question that blocks, the questions its subagents raise included, even one the user would see or feel. In a repo with a governance doc, as `practices/governance.md` describes, the stand-in skips its `None` and `Supervised` domains, whose judgments stay with a human, and raises their questions instead.

A question blocks only where its likeliest answer would contradict a written design or plan, or where a wrong guess would throw away most of the objective's work, because a run that halts at every gap makes little progress, and a finished prototype is cheaper to correct than a stalled one. Raise it, under the report's `Blocked`, and take another thread. Expect few, since the pre-flight raised what the work plainly needed.

Settle every other choice yourself, recording a call where `Decided without asking` in `practices/decisions.md` asks for one. Hand each answer back to the subagent that raised it through `SendMessage`, or in a new delegation whose plan carries it, as `Delegating` above weighs the two.

## Verifying
Verify each delegation before anything builds on it: read its diff or findings, the evidence its result cites, and any screenshot or render it produced. Run the project's full validation yourself whenever something has landed since the last run and no subagent is building, rather than rerunning each delegation's checks, because a rerun per delegation competes with the builds running beside it. Before the close, wherever a subagent touched source, run `git status --short` and the full validation once more, because a subagent can leave scratch edits behind.

Once relayed, a subagent's claim is the orchestrator's claim: a "never happens", "clean", or "verified" in the close states the search it covered, such as the inputs, cases, or files checked. A delegation that fails gets one retry with a corrected plan, then goes to an Opus subagent.

## Refining
When to refine is a judgment call, never a rule:
- **Timing** - an area is ready once the run's feature work on it is done and nothing queued will rewrite it
- **Risk** - a risky build about to lean on an area is a reason to refine that area first
- **Value** - a large body of new code, or code later work will copy, gains the most. A small fix gains too little to refine on its own

Never refine beside feature work on the same files, because the refine's baseline moves under it. At the close, an area left feature-complete and unrefined gets its refine where room remains, and is otherwise left as open work.

Hand each refine to an Opus subagent that invokes `/refine` in `autonomous` mode, its plan saying an orchestrator dispatched it, so it returns its raised items as `/refine` step 6 describes. Decide them under `Open questions`, taste proposals included, and have the answers implemented by resuming it with `SendMessage` or by a new delegation, as `Delegating` above weighs the two. It keeps a report of its own, holding its agent-owned calls. Where `/refine` is not installed, leave each refine as open work.

## Updates
Prefer less clutter to explicit updates. A turn that a subagent's notification wakes, and that changes nothing the user would act on, such as an interim result while others still run, ends without text. Where the harness asks for a status, post one line only if something landed or started since the last one, naming it, and otherwise no text.

Where the queue waits on one subagent that has been silent far longer than its work should take, check the modification time of its transcript or output file, never the content, which would pull the transcript into your context, and post one line if it looks stuck.

## Stopping
Stop only when the objective is met, when every remaining thread waits on a blocked question or an action only the user can take, or when the usage limit or the context left can no longer carry another delegation through verification. Finishing one body of work is no reason to stop.

## Report
Keep the report closable at every turn, because the user, not the stop rule, usually ends a long run: add a line to its sections as each thing happens. A message from the user that ends the run gets the close below before anything else. Besides a deviation from the objective, or why the run stopped, the body holds:

```
# Orchestrate <objective>

## Done
- <what landed, the validation that passed, and the report of a refine>

## Decided without asking
1. **<decision>** - <what was chosen, why, and the alternative given up>

## Blocked
- <the question, whole, why it blocks, and the work it holds>

## Untested
- <what no check exercised, and what would exercise it, saying where only the user can>
```

## Close
Close the run. One `Untested` entry covers each group of untested work that would be exercised together, and the refines `Refining` leaves go under open work. Then say in chat, in a couple of lines, what the run finished against its objective.
