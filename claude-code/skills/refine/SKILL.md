---
name: refine
description: Refine a slice of this project behind a strengthened test baseline, weighing simplicity against readability, maintainability, modularity, safety, and scale, fixing clear bugs, and raising every other behavior change for review. Best on feature-complete code before review.
argument-hint: "[scope] [guided|autonomous]"
---

# Refine

Target the best implementation of the behavior already there, weighing simplicity, readability, maintainability, modularity, scalability, safety, and security against each other. Simplicity is the usual lever, not the goal: some refinements earn their extra lines, and a line that costs the reader a second pass is not simpler. Modularity is high cohesion and low coupling: each unit, from a function to a doc, owns one concern whole and reaches others only through a narrow interface. Where a shorter shape couples two units and a longer one keeps them apart, prefer the longer, since the next change pays for the coupling.

Observable behavior is whatever anything outside the code can see: a public API's results, CLI output and exit codes, file and wire formats, persisted data, error text, side effects, and ordering or timing a caller could notice. Every change made without asking preserves it, however wrong it looks. Step 5 names the two exceptions: a **Harden** move, and a bug with one clear fix.

Every pass writes a report, under `practices/reports.md`: read that file before the first edit, and start the report once scope and mode are resolved, with `--skill refine` and a `--subject` naming the component where the scope is one. Before step 1, check for the dashboard, as `Record verbs` in `practices/agenda.md` describes, and where there is none, read `Without the dashboard` at the end of this skill too.

Ask every question this skill puts to the user as a questionnaire, under the questionnaire rule in `output-styles/concise-plus.md`.

## 1. Scope and mode

Scope is what this pass may touch. File and directory scope is absolute. Diff scope is loose: the diff plus the neighboring code and files it relates to. Diff a commit against the working tree (`git diff <commit>`), never against `HEAD`, so uncommitted work counts. Steer away from code a recent refine report covered, unless it has changed since that report: list the refine reports with `agent-dashboard report list --skill refine`, adding `--grep <path>` to narrow them to a candidate, read the `scope` and `result` fields of each with `agent-dashboard report show <name>`, and read no further. Whether it changed is the `result` comparison in `practices/reports.md`.

Scope given with the invocation is used as-is. Otherwise ask for it, offering these options and omitting empty ones:
- A component, feature, or set of files of your choosing, topical to recent work. Name it in the option
- The staged diff
- The unstaged diff
- This branch against the base branch: the branch `git symbolic-ref --short refs/remotes/origin/HEAD` names, or `main` where that fails
- The previous commit, unless `HEAD~1` is the merge base with the base branch, which makes it the branch diff

Mark exactly one option `(Recommended)`: the scope most worth refining now. Recommend the scope of the first open refine item on the agenda, or else, where the dashboard marks an area due, that area, because the rule on when to refine, under `What to record` in `practices/agenda.md`, already made that call. Otherwise judge by how much unrefined code a scope holds and how recently it changed, passing over code that work still open on the agenda will soon rewrite. List it first, then the rest in the order above. Unlike the other questions in this skill, scope always gets a recommendation, because some scope has to be picked and you have already surveyed the candidates.

A scope too large to carry through every step is cut to a slice, and the report's `Scope` section names the rest.

**Always out of scope:** adding features and implementing plans.

Mode is whether the pass may stop for the user. A mode given with the invocation (`guided` or `autonomous`, in any wording) is used as-is. Otherwise ask for it without a recommendation, in the same questionnaire as scope where both are open, offering:
- **Guided** - the user stays on hand to answer questions and review raised items. Interview them at any step where their answer would settle something faster or more surely than you could alone, such as the intent behind odd code, which validation route to take, or whether a bug candidate's behavior is deliberate. Items raised for review still wait for Step 6, so the user answers them together, and Step 6 puts the non-trivial decisions among them through `/consult`
- **Autonomous** - the user steps away after the mode question, and the pass ends in a report and agenda items. Go unattended there as `Unattended mode` in `practices/decisions.md` describes, saying "going unattended" unless the session already has, and follow it under Step 5's own, stricter rule on behavior changes. Steps 3, 6, and 8 say what changes, and Step 6 what changes again where an orchestrator dispatched the pass

## 2. Load guidance

Find and read the user's and the project's standards that apply to the files in scope: coding, testing, and writing rules, `CLAUDE.md` and `AGENTS.md` files, style guides, lint config. Step 5 converges the code on them.

Find the plan behind the scope, if one exists: a document the branch or commit implemented, matched by commit message, branch name, or topic. Read it for the intent the change serves. What it asked for is deliberate however odd it looks.

## 3. Baseline

Find the validation the scope warrants: build, lint, test, static analysis, runtime exercise, whatever the project prescribes.
- None exists: continue without validation, and Step 5 runs conservative
- It exists but is unreachable for now or needs the user (credentials, hardware, a manual exercise): in guided mode, ask the user

In autonomous mode, never troubleshoot validation with the user or rely on validation that needs their cooperation. Fix what you can alone, and otherwise fall back to the strongest validation that runs unattended, like a test subset, a build, or a runtime exercise you can drive yourself. Reach for static analysis alone (lint, type checks, compiler warnings, reading) only when nothing stronger runs. List each validation you could not run in the report's `Baseline`, so the user knows what still needs exercising.

Run it and record the exact commands, warnings and errors, passing test count, and, where the project produces reproducible artifacts, checksums of those that should stay invariant, so pre-existing failures stay distinguishable from yours.

## 4. Close the gaps in validation coverage

Survey the scope and list the changes Step 5 will likely make, noting bug candidates met on the way. Within the code those changes touch, find what no check defends and add a check that would expose a regression. Common gaps, not the full list:
- Untested lines, via the project's coverage tooling
- Behavior, contracts, and invariant outputs
- Failure cases that go unraised or unasserted
- Claims made by documentation or a docstring
- Suppressed errors
- A boundary that only sees well-formed input, like a parser given only valid text or a loader given only files it wrote

Coverage is the net under planned changes, not a goal: gaps outside them go to review.

A new check exposing behavior that looks wrong still asserts what the code does today, with a one-line comment marking it suspect. Carry it into Step 5 as a bug candidate, whose fix rewrites the check.

Iterate on the new checks alone until they pass, then repeat Step 3's full run. That is the baseline.

## 5. Refine

One rule: every change preserves observable behavior, except a **Harden** move from the Toolkit, which touches only paths that fail today, and a bug fix that **Bugs** below makes without asking. Every other behavior change goes to `Raise for review`. Within the rule, make any change that leaves the code better by the balance at the top of this skill, with whatever new files, build entries, and config it needs. Merge or delete a check only where another still defends its behavior.

With a solid baseline, be zealous: attempt a large restructure rather than agonize over it. Without validation, be conservative: only high-confidence changes verifiable by reading. Either way, do not manufacture churn in already clean code. After each change, run the narrowest checks covering it, and save the full run for Step 7. Where a safe change depends on a raised one, hold it and fold it into that item's options.

Interrogate every piece of complexity: each layer, option, branch, type, and file must be something the behavior, its maintenance, its safety, or a plausible scale needs, or it goes.

### Bugs

A bug is a defect that plausibly harms observable behavior: a crash, an unhandled failure, an off-by-one, a violated contract, a disputed doc (see **Document**). Hunt bugs first, and never sit on one silently. Code can be free of them, and a pass that finds none says so rather than promoting a surprise into a defect.

Fix a bug without asking where it has one clear fix: the fix Step 6 would offer as a lone `Implement`, or mark `(Recommended)`. Raise a bug whose fixes are a close call, because picking among them is the user's judgment. Cover each fix with a check that fails before and passes after.

### Toolkit

These moves are where refinement usually hides, not the limit of what is allowed:
- **Delete** - what no caller needs, with the tests, docs, config, and dependencies that only served it
- **Prune comments** - across the scope, touched or not. A comment survives by warning of a pitfall, recording an expensive-to-learn fact, or giving a why the code cannot say, in one line where possible. Delete the self-evident, what a better name would say, decision history, commented-out code, banners, narration, and docstring text beyond a public API's contract. Where a comment props up unclear code, fix the code instead. Expect comment words to fall by over half on a first sweep
- **Document** - docs and docstrings tied to the scope, and anything this pass invalidated (a renamed symbol, moved path, changed command): simplify them, align them with the code's vocabulary (or fix the code where the doc's word is better), regroup them so a reader finishes each task in one doc, and fix grammar and stale content outright: a path that no longer exists, a command that fails, a symbol since renamed, a description the behavior contradicts. Verify a correction by running the command or following the path. Where something besides the doc backs its side (a plan, spec, test, commit message, or caller relying on it), the doc is disputed instead, and a disputed doc is a bug
- **Align** - code with the project's own conventions (its style guide, lint config, and consistent existing practice in verbs and nouns, error handling, structure, file layout, and test style) and, where they are silent, with the user's language files from Step 2. Every departure is a target, and code doing the same job in two ways converges on the project's most mature and common shape. Tests keep asserted inputs and expected values verbatim
- **Consolidate** - each fact defined in several places (a constant, default, list, schema, mirrored enum, doc restating code) onto one source of truth, and duplicate logic onto one implementation
- **Model** - a concept the code spells out ad hoc (scattered literals, parallel lists, flag combinations) into a type, such as an enum, table, or record, so the next case costs one line. Only where the code already repeats the concept, never for a case nobody has asked for. Dependent bools always qualify, and a combination they reach today but the logic never meant is a bug
- **Harden** - handle a failure mode the code leaves unhandled, and validate untrusted input at its boundary, where no plausible input reaches the failure today and every path that succeeds today stays unchanged. A failure plausible today is a bug
- **Extract** - a separable concern into its own file, and a long function's steps into named helpers until its body reads as their summary. Stop before a helper's name says no more than its body, or one idea scatters across files
- **Decouple** - a unit that reaches into another's internals (its data layout, private state, or a path, name, or format the other owns) onto an interface the owner exposes, adding one where none exists, so a change inside the owner stays there. A one-off solution to one case of a family the code already serves becomes the general unit with the case as its argument
- **Inline** - pass-through wrappers, single-implementation abstractions, one-caller helpers, single-use variables. Keep a thin layer that names a concept, isolates a dependency, marks a module boundary, or serves as a test seam
- **Flatten** - depth in any form: nested conditionals, loops, ternaries, callbacks, data, type or directory hierarchies. Stop at dense one-liners and chained ternaries, and at structure that mirrors the domain
- **Replace** - hand-rolled code with the standard library, an existing dependency, or a project utility
- **Narrow** - an interface to what is used: `public` to `private`, file to function scope, a parameter type to what the body touches, an optional never absent. Each value takes the least powerful type or structure that does the job: a constant over a macro, an enum over a string, an array over a map, a function over a class
- **Optimize** - time, memory, and CPU cost, as a refactor along another axis: a better algorithm or structure, redundant work removed, where the result reads no worse and the cost matters at a plausible scale
- **Rename** - an identifier until it says what the thing is or returns, and each concept onto the one word the code already uses, in code, comments, tests, and docs
- **Move** - a symbol to the layer owning its concept or the file its callers already open, and declarations, imports, and sections into reading order
- **Format** - with the project's formatter and lint autofixes, never to taste

### Raise for review

Raise rather than make, however good:
- A bug whose fixes are a close call, and any other change to observable behavior
- Where Step 2 found a plan, a change that contradicts it or serves none of its intent
- A deletion, rename, or signature change whose callers cannot all be found and updated (external consumers, reflection, string-keyed dispatch, a symbol named only in config)
- A change safe by every rule above that a reviewer could reasonably reject on taste, where neither the standards nor simplicity settle it: a new abstraction or layout, a naming scheme, a departure from a pattern the authors evidently chose, a pick between two conventions the project uses
- A risky restructure of load-bearing code
- Work too large for this pass

Except an agent-owned decision: one the project's governance doc or instructions give to the agent, as `practices/decisions.md` defines it, such as a tuning constant or a layout choice. Make that decision yourself in every mode, because raising it hands the user a decision they delegated. Implement it unless it is a risky restructure or too large, and where the user could observe it and might plausibly veto it, as `Decided without asking` in `practices/decisions.md` describes, record it the moment you make it with `agent-dashboard call add --report <this pass's report>`, as `Calls` in `practices/agenda.md` describes, which lists it under the report's `Decided without asking` unless its domain's authority is `Autonomous`.

## 6. Review

Open agenda items an earlier refine report opened that fall in scope join the raised items, read from that report by their ID: `agent-dashboard report list --skill refine --open` lists the reports with an item still open, `report show <name>` gives each one's items, and `item show <id>` says whether an item is still open. Check each against the current code first, locating it by its description since line numbers drift. An item already addressed, or whose code is gone, closes as resolved instead of being raised again. An earlier veto list of taste proposals joins as its proposals, one raised item each, and once they are settled, the work item that applies them closes with it.

Walk the user through every raised item in one questionnaire, one question per item, bugs and other behavior changes first. Each question explains in plain terms what the code does and why, what is wrong, and the risk. Leave out an item in a domain the project's governance doc sets to `None`: it goes under `Needs your review`, and Step 8 routes it as `practices/governance.md` says, because no agent works in that domain.

Options are the item's alternatives, each stating what it changes. Mark one `(Recommended)` and list it first only where it is strongly advisable over the rest, giving the reason, because a mark on a close call steers the user away from a judgment that is theirs. Where there is no real alternative, offer a single `Implement`. Offer no option to skip or drop an item, since the questionnaire's `defer` and `drop` answers already do both. Show a short before/after where the choice is between code shapes.

Hand the items that are non-trivial decisions to one `/consult` through the `Skill` tool instead, before the direct questions, because a bare question carries too little context for them. `practices/decisions.md` defines the line: read it before sorting the items. Its subject lists each item's ID, location, and alternatives. Ask an item with a lone `Implement` directly.

Implement what the user chose. A new item the user defers goes into the report's `Needs your review`, and a new item dropped is left undone and unrecorded. An earlier item deferred keeps its agenda item and stays in its own report.

In autonomous mode, skip the walkthrough: still close earlier items as resolved where the check above finds them addressed, leave every other earlier item where it is, and carry every new raised item, with its options and any recommendation, into the report's `Needs your review`. A raised item whose only ground is taste, under the taste bullet of `Raise for review`, goes under `Taste proposals` instead, because nobody is there to weigh it and one item per proposal builds a queue the user never clears.

Where an orchestrator dispatched this pass, as its plan says, it stands in for the user: instead of the walkthrough, end your turn by returning every raised item, taste proposals included, labeled `R1`, `R2`, and so on, with the question, options, and any recommendation Step 6 would put to the user. Leave Steps 7 and 8 until it answers, so the report is written once and IDs go only to the items still open after its answers: an ID taken for an item it then decides never reaches the agenda. Implement the orchestrator's answers when it resumes you, as you would the user's. An item it decides goes under `Changed in review`, opening with its label and `(orchestrator)`, and one it leaves open goes under `Needs your review`. Return the call IDs of your agent-owned decisions with the raised items, so the orchestrator can weigh them with the rest. Where the harness cannot resume you, fall back to autonomous mode.

## 7. Validate

Re-run the baseline. Every signal must match it or improve.

Some deltas are the point: a fix flips a check that encoded the defect, deleted code takes its tests, an extraction splits a test. Note each intended delta in the report, and fix or back out anything else. A backed-out bug fix or approved item goes under `Needs your review` with the failure.

Then audit every prose file this session wrote against the writing standards.

## 8. Report

Close the run as `Closing a run` in `practices/reports.md` describes. The items it opens are one for each item in `Needs your review`, raised as a decision where it offers the user a choice, its question built from the item's explanation and options as Step 6 would ask it, or added as `practices/governance.md` routes a `None` domain. Where `Taste proposals` is not empty, they also open one veto list holding them and the work item that applies them, blocked by it, as `Veto lists` in `practices/agenda.md` describes: every proposal the user does not veto gets applied by a later session, so word each option as the change it makes and where. The agent-owned decisions open none, since `call add` recorded each one worth a review, and the server lists those calls under the report's `Decided without asking`, beside a `Done` section for the items the pass closed, as `Body` in `practices/reports.md` describes. The items it closes are every earlier item this pass closed, as resolved when implemented or found addressed and as dropped on `drop`, and any item asking for this scope to be refined. Where the scope is a list of paths, the report's `result` is the `scope-hash.sh` output for them, taken now that the last edit to the scope has landed.

The body after the front matter is a terse log of fragments, one line per item, no restating the diff. Keep the headings verbatim and in this order, omitting a section only when it is empty. Give options only where two or more real ones exist, and a `Recommendation` line only where Step 6 would mark one `(Recommended)`.

```
# Refine <subject, or the scope in a few words>

## Scope
<the slice taken, and what was left for a later pass>

## Changed
- <one line per change class, never per file, like: Inlined 4 one-caller helpers in parser/>

## Fixed
- <one line per bug fixed without asking: defect, trigger, fix>

## Changed in review
- <one line per item approved in Step 6, a bug fix as: defect, trigger, fix>

## Needs your review
1. **#<id> <Title>** (`path:line`) - <proposed change>.

- (a) <option>
- (b) <option>

Recommendation: (a)

## Taste proposals
Veto list #<decision id>, applied by #<work item id>
- <one line per autonomous taste-only proposal: what it would change, and where>

## Baseline
- `<command>` - <anything noteworthy>
- <each intended delta from Step 7, like: 3 tests deleted with parser/legacy.py>
```

Name the submitted report and give the highlights in a sentence or two.

## Without the dashboard
In a project with no dashboard, the pass records as `Without the dashboard` in `practices/agenda.md` describes, and the steps above change where they lean on the agenda:
- **Scope** - no earlier refine report or refine item exists to steer by, so recommend a scope by how much unrefined code it holds and how recently it changed alone
- **Review** - no earlier item joins the raised items
- **Report** - `Needs your review` and `Taste proposals` hold the pass's unanswered questions themselves, so the close raises no decision and no veto list, and `Taste proposals` drops its `Veto list` line. The calls the pass records go under `## Decided without asking`, after `Changed in review`
