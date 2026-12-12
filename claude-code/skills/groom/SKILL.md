---
name: groom
description: Bring one dashboard project's agenda up to date with the repo and into the item format, starting from the server's agenda findings - close what is done, fix headlines, blockers, kinds, questions, and goal objectives, add due refine items, and raise what only the user can settle. Changes only the agenda.
disable-model-invocation: true
---

# Groom

An agenda falls behind its repo and drifts from the item format: a commit finishes an item nobody closes, a headline runs long, a wait or a source sits in prose, a user task holds work an agent could do, a decision waits with no question, goals go without objectives or multiply. Groom brings one project's agenda back in line, so the sessions working it from the top do the right work, and the user's queue holds only what is theirs.

Read `practices/agenda.md` first. This skill applies its rules on items, kinds and blockers, decisions, calls, veto lists, goals, and `Reconciling`, and names them rather than restating them.

The pass changes the agenda and nothing else: no tracked file, and nothing under `.agent/` but its report draft. That makes it research, which the dashboard runs read-only beside other sessions. It asks nothing in chat, even with the user at the keyboard: what it cannot settle it raises, and the user answers on the dashboard when they choose. It leaves the order of items and goals to `/consult agenda` and the inbox to `/triage`, placing only the items it adds.

## 1. Start
Run `agent-dashboard status`. Where the command is missing (exit 127) or the directory is in no project (exit 4), there is no agenda to groom: say so in one line and stop.

Start the report under `practices/reports.md` with `--skill groom` and no subject, since it covers the whole agenda. Link every record the run makes to it with `--report`: closes, items, calls, and decisions. Then read:
- `agent-dashboard governance`, for the project's `Management` level, which decides how much the pass settles itself, as section 2 describes
- `agent-dashboard findings`, what the server finds wrong without judgment: long headlines and titles, tags in a headline, decisions never asked, waits, sources, and statuses in prose, goals without an objective, and too many goals. A finding is a lead, not a verdict: its prose patterns also match honest prose, such as a sub-bullet that names a wait as background
- The newest groom report, from `agent-dashboard report list --skill groom` and `report show`, whose `Findings left` you skip unless the item changed since
- `agent-dashboard goals`, `items --all`, and `item show` for each item as the walk reaches it

## 2. What the pass settles
Each change falls in one class, by how easily the user undoes it:
- **Standing** - what `practices/agenda.md` already directs every session to do: close an item proven done or moot, with evidence; move a tag, a wait, a source, or a status out of the text into its field: the kind or model, a blocker, a reference, or a status entry; give a never-asked decision its question; draft a missing goal objective; add a refine item
- **Cheap to reverse** - a judgment one command undoes: rewrite a headline, retype or split an item, convert a never-asked decision to research, rename a goal whose title is over the limit
- **The user's** - a goal merge, a close or drop on partial evidence, and the definition of an item too thin to act on. Raised at every level, as section 5 describes

The `Management` level decides the first two:

| Level | Standing | Cheap to reverse |
| --- | --- | --- |
| Autonomous or Delegated | Make it | Make it. Record a retype, a split, or a goal rename as a call with `--domain Management` the moment it is made, and settle a headline rewrite without a record |
| Supervised | Make it | Propose it in one veto list |
| None | Add one user task whose steps are the exact commands of every such change, in order | The same |

A call is reviewed after the change exists, so only a change one command undoes is made before the user sees it.

## 3. Walk the items
Take each open item in agenda order, from its `item show`:
1. **Reconcile** it as `Reconciling` classifies, against the repo, git history, `doc/`, `outbox/`, and earlier reports. Close a resolved one with `item resolve`, and drop one made moot, such as by code that is gone or another item that covers it, with `item drop`, each with its evidence. An unclear item, or one possibly outdated with no proof either way, joins the veto list of closes
2. **Fix the format** its findings and your reading show. Cut a headline over 100 characters, or one carrying more than its one point, to that point, moving the rest into sub-bullets. Move a tag out of a headline into the field it names. Turn a wait in prose into a blocker, first adding the blocking item where none exists, as `Kinds and blockers` describes, and a source in parentheses into a reference. A wait on a pull request merging or a release, named only in a headline such as "When P4 merges, tell the team", is such a wait: add the user task or dated research item for the event that `Kinds and blockers` gives, block the item by it, and cut the wait from the headline. Move a status sub-bullet into a status entry, dropping the sub-bullet. Leave honest prose a finding matched, and list it under `Findings left`
3. **Check its kind.** A user task an agent could do whole is retyped to work, or to research where it changes only the agenda and `.agent/doc/`. One an agent could do in part is split: the user task keeps the user's part, and the agent's part is a new item added after it. A user task whose effect an agent can confirm gets a `--check`. A user task the server made from a blocked note, as its status log says, becomes the decision or dated research item its wait is, where the wait is not a task of the user's. A work item that only looks into a question is retyped to research
4. **Ask a never-asked decision.** Write its question with `decision ask`, as `Decisions` describes, where its options can be laid out now. Where they still need research, retype it to research instead, keeping the items it blocks blocked by it
5. **Judge whether it can be acted on.** An item whose done state you cannot state from its text, its references, and the repo, such as a headline naming an area with no outcome, joins the decision of definitions

## 4. Goals and refines
For each open goal but `General`:
- With no objective, draft one as `Goals` describes, from its title, its items, and the docs they link, adding no scope its items do not support
- With a title over 100 characters, rename it to its point

Where the findings say the project holds too many goals, or a goal is not a milestone as `Goals` defines one, list the merges into the milestones their items advance, for the merge decision.

Then add the refine items the moments in `What to record` call for, a due mark in the findings included, widening an open refine item rather than adding a second. Each refine report's `scope` names the areas it refined, and rerunning `bash practices/reports/scope-hash.sh` on them, against its `result`, says whether each changed since, as `practices/reports.md` describes.

## 5. Raise
Raise what the walk collected, each as `Decisions` and `Veto lists` in `practices/agenda.md` describe, with the whole question, so the user can answer from the Decisions tab with no other context. Raise each only where it has an entry:
- **Closes** - one veto list of the items to close or drop on partial evidence, each option saying what it closes, the evidence for and against, and whether it resolves or drops. The work item that applies the unvetoed options is blocked by it
- **Changes** - under `Supervised`, one veto list of the cheap-to-reverse changes, each option the change and its item, with the work item that applies them blocked by it
- **Merges** - one veto list proposing the goal merges, each option `goal merge` of one goal into another with the reason, since goal order is the user's. The work item that applies them is blocked by it
- **Definitions** - one decision with a question per item too thin to act on, each option a definition you can read into it, plus dropping it. Block the item by the decision

## 6. Close
Close as `Closing a run` in `practices/reports.md` describes, the closes and the items above already linked. The body holds only what no record does:

```
# Groom <project>

## Findings left
- #<id> <the finding, as `findings` words it> - <why the prose stays>
```

In chat, report in a couple of lines how many items the pass closed and changed and what it raised, since those changes are the whole of its work. Leave out the agenda's other counts unless the user's message mentions the agenda, as `Chat reports` in `practices/agenda.md` describes.
