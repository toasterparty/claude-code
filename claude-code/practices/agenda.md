# Agenda
The agenda lists what is still open in a project on the agent-dashboard, for two readers: a fresh session asked "What's next on the agenda?", and every session closing out its work. A good session closes more items than it adds.

It lives on the dashboard's server, which the user reads and answers from its pages. Read and write it only through the `agent-dashboard` command, run from the project's directory or any directory under it. Before reporting a task done, record what the session resolved and left open, because the next session knows only what the agenda says.

This file holds what every session in such a project needs. `practices/dashboard.md` holds the rest, and is read by section: find the headings with a search for `^## `, then read only the one your task names.
- `Run steps`, then the section named for the skill - before running `/orchestrate`, `/refine`, `/consult`, or any other skill that keeps a report
- `Reconciling` - before starting an item already on the agenda
- `Goals` - before work in a goal that has no objective, and before adding, changing, or closing a goal
- `Order` - before moving an item or a goal
- `Veto lists` - before raising a batch of proposals
- `Governance` - in a project with a governance doc, before deciding who makes a decision or recording a call
- `Other projects` - when the work touches another project of the account
- `Reading` - to look up what is open, answered, or closed
- `Question drafting` - on Opus or above, before writing about ten questions or more, or handing a cheaper subagent research that a decision waits on

Any number of sessions may record at once. A subagent records its own work as the brief its parent wrote directs: it adds the items its work leaves open and closes the ones it settled, linking its report where it writes one, and lists both in its result. It never raises a decision: it returns each question to its parent in its result, and an orchestrator stands in for the user on what its subagents raise.

## The command
`agent-dashboard help` lists the subcommands, and `agent-dashboard <subcommand> --help` gives each one's flags. Item IDs are accepted as `12` or `#12`, and goals as `3` or `G3`.

A non-zero exit means the command did nothing, and its error text says what to do:
- `1` or `2` - the request was refused, or its arguments are malformed. Fix it and run it again
- `2` with `unrecognized subcommand` or `unexpected argument`, for a subcommand or flag these files name - this host's `agent-dashboard` is too old to know it. Tell the user to run `! agent-dashboard update`, carry on with what it does know, leaving out that flag, and leave a deliverable in `.agent/outbox/`, or `.agent/outbox/<goal's slug>/`, which a build that old still copies to the dashboard
- `3` - the dashboard is unreachable. Say so in your final message and stop, since no record of the work can be kept
- `4` - the directory is in no dashboard project, so this file does not apply and skills run as they are written. Only the user adds a project, by running `agent-dashboard add [<name>]` in its root: never run it yourself. Where the task needed the agenda, tell them so

A dashboard session, one the dashboard started, runs with its goal set, and commands act on that goal unless `--goal` names another. Elsewhere, what you add goes in no goal unless `--goal` names one, which `agent-dashboard goals` lists, and listings cover every goal. `--goal none` names no goal.

## What to record
Open work includes design not yet created, functionality not yet implemented, questions not yet researched, decisions not yet made, verification not yet done, plans not yet executed, incomplete plans not yet `/consult`ed, feature-complete code not yet `/refine`d, data not yet gathered, releases not yet made, and tasks outside the project's scope or an agent's reach, for the user to carry out.

A change only the user can settle, one that is controversial or whose details the user contested or showed interest in, is never a work item, because nothing in a work item makes the user settle it. Already made, it is a call. Not yet made, it is a decision, and several small ones are one veto list. Routine changes get neither.

Skip work that is minor and cannot be forgotten, especially when something else already forces it, such as a check that gates a merge or a step the running plan lists. Never add an item for committing or pushing a session's own diff, because the user owns both.

**Research** - an unknown outside the session's task becomes a research item rather than a detour, stating the question and what its answer would change. Its output is a change to the agenda and `.agent/doc/`, never to a tracked file, so it runs read-only, and the dashboard lists it ahead of building. Where the answer feeds a decision only the user can make, whoever completes the research raises that decision, with its whole question. Research worth doing only on one answer of a pending decision is blocked by that decision.

**Refining** - feature-complete code passes through `/refine` at least once, though not after every change. Weigh the risk of building on unrefined code, what the refine would gain, and how soon queued work will rewrite the code. Make that judgment at each of these moments, and where a refine is worth it, add a refine item naming the area, or widen one already open:
- **A feature finished on an area** - a feature, a rewrite, or a large fix, such as the last screen of a menu port
- **Risky work about to lean on the area** - such as a save-format migration on an unrefined serializer. Block the risky item by the refine item
- **The goal whose work touched the area about to close** - before `goal confirm`, adding the refine item to that goal
- **An area the dashboard marks due** - the session that sees the mark adds the item

Where open items will still reshape that code, they block the refine item. A small fix gets none. Sessions take a refine item in agenda order like any work, and the user drops one they judge not worth it, so never ask whether to refine.

## Items
An item is one piece of open work: a work item or a research item for an agent, a user task, or a decision. It has a permanent ID and a one-line headline stating what is open, and nothing else: no tags, and never its source in parentheses. A document that carries the detail is a reference. Sub-bullets carry short background a later session would otherwise rediscover: a finding, a constraint, an approach already ruled out. Where the work stands now goes in the status log, as `Status` describes, never in a sub-bullet. Anything longer goes in a referenced doc: an item never holds reports, code snippets, proposals, plans, or data.

```
agent-dashboard item add --headline "<one line>" [--goal G3|none] [--kind work|research|user-task] [--sub "<line>"]... [--ref "<label>=<target>"]... [--step "<line>"]... [--check "<line>"] [--not-before YYYY-MM-DD] [--blocked-by 12,13] [--model fable|opus|sonnet] [--before 14 | --after 14] [--report <name> [--untested]]
```

It prints `added #57 to G3`. Insert the item where its priority puts it, since the order decides what the next session works on.
- `--headline` - at most 100 characters, as are goal titles and the text of calls. The command refuses a longer one, so move the rest into a `--sub`
- `--sub` - one sub-bullet. A value that starts with spaces and `- ` nests one level deeper
- `--ref` - an `http(s)` URL, a report name, or a path under `.agent/` written without that prefix, with an optional `#anchor`, as `--ref "design=doc/hud-blending.md#pause-screen"`. Never an inbox entry. An item, decision, or call about a pull request carries its URL, as `--ref "PR 188=https://github.com/<owner>/<repo>/pull/188"`. The user: "A decision like this should include a hyperlink to the PR". One about a deliverable references the path `outbox add` printed, as `--ref "PR body=outbox/phase-1/pr.md"`. One built on the user's own words links the doc that quotes them rather than paraphrasing
- `--step` - one step of a user task, in order. A user task states what the user does as steps, not sub-bullets
- `--report` - the report of the run that opened the item. `--untested` with it marks work that run left untested

A document with several open points gets one item per point, each referencing it, so the user can rank them apart. Group points that would be resolved together into one item.

Never write an ID anywhere, a report included, before the command has printed it. Write a number from outside the agenda, such as a pull request, without the `#`, as in `PR 188`. An item split in two keeps its ID on the part that stays, and the part split off is a new item added with `--after` the first.

## Kinds and blockers
- **Research** (`--kind research`) - closes by becoming the decision it worked out, by resolving once it raised what it found, or by dropping as moot
- **User task** (`--kind user-task`) - only the user can carry it out: a check on their hardware, a step needing their credentials, an action on a PR, a task outside the project. They mark it done on the dashboard. Where an agent can confirm it took effect, give it `--check "<one line an agent verifies>"`: their `Done` then leaves it open as `verifying` until a read-only session runs the check, which closes it with `item resolve`, or returns it with `agent-dashboard item check-failed <id> --text "<what failed>"`
- **Decision** (`decision add`) - only the user can make it. No session makes it on its own lean, even where it would recommend an answer
- **Model** (`--model`) - the model a session working the item should run, where the work needs more judgment, or less, than the default

Every blocker is an item, so blocked work always waits on someone. Never write a wait into a headline alone, such as "When P4 merges, tell the team".
- A wait on the user's answer is blocked by that decision, and a wait on their event or action, such as a release that is theirs, by a user task
- A wait on an event outside the user's hands, such as an upstream release, is blocked by a research item to check whether it happened, dated with `--not-before YYYY-MM-DD` so it is not doable before a recheck is worth it
- A pull request merging, or another git event, gets one blocking item per event. Where the user or their team makes it happen, that is a user task named for it, such as `P4 merged`, with the pull request as its `--ref` and a `--check` such as "`gh pr view 188` shows it merged". Otherwise it is a dated research item

Set a dependency on the blocked item only. The server clears a blocker once it closes. `item edit <id>` changes any of these later, as its `--help` lists: `--add-blocked-by 13` adds a blocker, `--blocked-by` replaces them all, and `--kind` retypes an item, to `decision` with `--question`.

## Decisions
Where a question goes depends on where the session runs, and no question goes in both places. The user: "Local sessions prefer to ask inline, I am often wanting lowest latency possible in a single-threaded mindset. Dashboard are the opposite context/strategy."
- **A session at a terminal** - asks every question in chat while the user is there, the plain ones included, as `practices/decisions.md` describes. Once it goes unattended, it raises them on the dashboard
- **A dashboard session** - raises every question as a decision and carries on with other work, or ends, because the user is not at its terminal and reads its final message on the session's page. Only a skill the user started there to interview them, such as `/consult` or a guided `/refine`, and the readiness question of `/orchestrate`'s pre-flight end the turn on a question, which the page shows as a form, and the answer resumes the session

Raise a decision the moment it is known, with its whole question and the context a `/consult` would give it, because the user answers from the question alone, long after the session has ended:

```
agent-dashboard decision add --headline "<one line>" --question - [--goal G3] [--sub "<line>"]... [--ref "<label>=<target>"]... [--blocked-by 12,13] [--before 14 | --after 14] [--report <name>] <<'EOF'
preamble = """
Optional markdown above the first question: background the questions share."""

[[question]]
heading = "The question?"
elaboration = """
Markdown: what is at stake, data, examples."""
picks = "one"

[[question.option]]
text = "**The value it puts first:** an option, and what it leads to."
recommended = true

[[question.option]]
text = "**Another value:** another option, and what it leads to."
EOF
```

`--question` takes this TOML file, or `-` for stdin. The content follows the questionnaire rule in `output-styles/concise-plus.md`, except that the file sets what that rule's layout says in words: `picks = "several"` makes a choose-all-that-apply question, and `recommended = true` marks the recommended option. Each option is one line. The command prints one line per question saying what the form will show, as `question 1: one pick of 3, b recommended`. Where a line is not what you meant, drop the decision with `item drop` and raise it again fixed.

Then block the work that waits on it, and start at once on other work, or end. Read `agent-dashboard answers` between steps and fold each answer in as it lands.

A design gap is known the moment a session meets it: a choice that later work will need, that nothing written settles, and that only the user can make. Ask or raise it then, even where the session's own task does not wait on it. The user: "The ideal orchstration has has all the answers it needs before it starts." Where the options still need research, add the research item instead.

`item edit <id> --kind decision --question -` turns a finished research item into its decision, and `agent-dashboard decision ask <id> --question -` sets or replaces an open decision's question before any part of it is answered. `agent-dashboard decision answer <id> --text "<the user's words>"` closes a decision with an answer the user gave in a session, word for word, so use it only for the user's own answer to that question.

A commit settles no decision and accepts no call, because the user commits a diff in bulk. Neither does any model's review, whatever a governance doc says.

## Calls
A call is a choice worth a record, as `Decided without asking` in `practices/decisions.md` defines one, never a routine choice. Record each the moment it is made, not at the run's close, so the user can accept or veto it on the dashboard even where the run never closes:

```
agent-dashboard call add [--question "<the design question, ending in ?>"] --text "<what was built>" --context "<the background that made the choice come up>" --alternative "<the alternative given up>" [--item 14] [--ref "<label>=<target>"] [--domain "<governance domain>"] [--group CG2] [--goal G3] [--report <name>]
```

It prints `added C4`, an ID of its own. Give `--question` only where the call settles a design question the user was never asked and may have an opinion on, as that section says, with `--text` as the answer built: `--question "Should a button start its session at once?" --text "It starts at once, with no model pick"`. Both are at most 100 characters. Record any other choice worth a record without it, and the dashboard hides that call from the user's review. `agent-dashboard call edit C4 --question "<question>"` adds or corrects one, and `--clear-question` removes it.

`--context` is markdown for a reader who has not seen the run, never repeating `--text`, because the user reviews the call from it. Every other value is one line. `--item` names the item the call shaped, and `--ref` the doc or spec section.

When several calls will share background, such as those of one design pass, open a group first: `agent-dashboard call group --title "<what they share>" --context "<the shared background>" [--goal G3] [--report <name>]` prints `added CG2`. Add each call with `--group CG2`, keeping its `--context` to what is its own.

A vetoed call shows in `answers` and in `call list --vetoed`, with the user's note: revert it or do what the note asks, then record that with `agent-dashboard call supersede C4 --by "<one line, such as reverted in a1b2c3d>"`. A call a later call replaces is superseded with `--by C7`.

## Status
`agent-dashboard item status <id> --text "<one line>"` logs where an open item stands now, in a line that reads alone, as "Ported the pause screen. The inventory screen still draws straight alpha". Add one when a session leaves an item partly done, or learns something that changes what the next session does first. The server logs closes, answers, and unblocked items itself, so never restate those.

## Updating
Close what the session resolved and add what it left open. A session that changed nothing open leaves the agenda alone.

```
agent-dashboard item resolve <id> --evidence "<one line>" [--report <name>]
agent-dashboard item drop <id> --evidence "<reason>" [--report <name>]
```

Name a report in the evidence by its file name. To narrow an item instead of closing it, use `item edit <id>` with `--headline`, `--sub` (replacing every sub-bullet), `--add-sub`, or `--clear-subs`, and the same forms for `--ref` and `--step`. Where it is partly done, add a status entry as well.

Either command names each doc in `doc/work/` that no open item links any more. Move what still holds into its subject's doc, then archive it as `Working files` describes.

## Working files
The dashboard holds the user's inbox, the deliverables handed to them, and the archived docs. `.agent/` holds the rest, as `practices/agent-dir.md` describes.
- **Inbox** - the notes, files, and links the user submits, and the notes other projects send. `agent-dashboard inbox list` prints the untriaged ones, as `E341 note, submitted 2026-12-15, goal G1 Phase 1: <headline>`, and `--all` adds the triaged and archived. `inbox triaged` marks one, as `Inbox independence` below describes. `inbox show E341` prints one that is text. `inbox get E342...` writes the files of others, such as an image, to `.agent/scratch/` and prints their paths, for `Read`. A file dropped in `.agent/inbox/` becomes an entry within the hour
- **Outbox** - `agent-dashboard outbox add <path>... [--goal G3|none]` hands over a deliverable, as `Deliverables` in `practices/agent-dir.md` defines one: a file, or a folder with its tree. It prints the path it took, as `added outbox/phase-1/pr.md`, in the folder of the session's goal unless `--goal` names another. Adding the same name again replaces the file. To replace a folder, run `outbox remove <path>` first, since adding keeps the files the new one lacks. `outbox list` prints what is there, and `outbox get <path>...` writes it to `.agent/scratch/`
- **Docs** - `agent-dashboard doc archive <path>...` moves a finished doc under `.agent/doc/` to the server, where the links to it keep working. `doc list --archived [--grep <text>]` finds one, and `doc show <path>` prints it. `doc restore <path>` writes an archived one back to `.agent/doc/`, where nothing may be at its path, and counts it as live again
- **What the user can open** - `doc/` and `scripts/` are copied to the dashboard after each turn. `scratch/` and `git/` never are, so a path there tells a reader of the dashboard nothing

## Inbox independence
No item names, links, or depends on an inbox entry, because an item has to stand alone for the session that takes it. Triaging an entry means carrying every action it implies into items, with a distillation in a doc under `.agent/doc/` linked where the detail runs longer. A plan not yet executed is copied whole into `doc/work/`, since the executing session must read all of it.

The session that triages an entry then records what it became, on the entry rather than on any item: `agent-dashboard inbox triaged E341... --items 12,13`, naming the items added for it, decisions included, and those that already covered it, or `--no-items` for an entry that led to nothing. Entries that led to different items take a command each. The dashboard archives an entry once every item it names is closed, and one with `--no-items` at once. The user: "You/dashboard is responsible for archiving done/resolved inbox items." Only the user takes back a note that is not yet triaged.

## Chat reports
The user: "Don't mention agenda updates in chat unless I mention them explicitly". So a reply, a task's closing reply and a skill's close included, gives agenda counts, or names the items a session added, closed, or changed, only where the user's message mentions the agenda, its items, or the dashboard. Otherwise describe the work done, and what is left of it, by what it changes in the project. Where the user's message does mention them, give counts by kind, as in "Resolved 3 items and added 2. 12 decisions and 2 user tasks wait on you.", without item IDs mid-sentence.

An item that needs the user's action, and holds up much of the work until they act, gets one line either way, such as a decision just raised that blocks most of the objective: say what it is about in words, with its ID after.

Items you are about to open count as agenda state: the context of a question about them gives their number and kinds, never a table of the items or their options. When the user asks which items, or to choose between items, name each one. A question that ranks items names only those it asks to rank.

## What's next
Answer "What's next on the agenda?" with the top item of the top goal in `agent-dashboard items`: what resolving it takes and why it ranks first, then a line each for the next two. Stop there. The user agrees or reorders, then asks next turn to implement it or to walk through its decisions.

Answer "What's on me?" with `agent-dashboard items --all --kind decision` and `items --all --kind user-task`, by goal in agenda order, and point the user to the `Decisions` and `User tasks` tabs of the project's page, where they answer them.
