# Governance
A project may carry a tracked `doc/maintainer/governance.md`, which sets the agent authority in each domain of the project, so the user hears only about the domains they kept. The user may also keep an untracked `.agent/governance.md` of the same form, to govern their own agents in a repo whose tracked doc they do not set, or that has none: each of its rows replaces the tracked doc's row for the same domain, except that no doc raises `Governance` above Supervised, and the rest of the tracked doc still applies. Both are opt-in: create or change one only when the user asks, because a session that wrote one would be granting authority to itself.

A domain the docs leave without a row or with a blank cell takes the default level the user set for it at the project's account, on the dashboard's Settings, and is Supervised where they set none. Only the user sets an account default, on that page: no command writes one. `agent-dashboard governance` prints the level each domain holds in the project and what sets it.

The `Dispatch` domain has one row per class of session the dashboard may start without the user's click: `Dispatch: Task check`, `Dispatch: Inbox triage`, `Dispatch: Research`, and `Dispatch: Clone work`. Its levels are the account's, each starting Supervised, and only a row of the personal doc overrides one for a project. The tracked doc stays silent on `Dispatch`, since it is the user's trust in their own dashboard.

Read the levels before deciding anything. The session-start hook loads the docs and, after them, the table `agent-dashboard governance` prints, which binds where the two differ, so a session usually holds both already. Where the dashboard is unreachable or the project is not added, the docs alone hold, a blank cell Supervised, and a repo with neither doc follows `practices/decisions.md` alone.

The doc's own preamble defines its levels, for readers who never see this file, and governs where the two differ. The bullets below add only what each level means for this configuration's agenda, reports, and decisions:
- **None** - a command the session hands the user is one they can paste with the `!` prefix, so it runs in the session. Work the session would otherwise do unasked becomes a user task, added with `agent-dashboard item add --kind user-task`, with the work that needs it blocked by it.
- **Supervised** - an approved intent is one the user gave or accepted: their request, or an agenda item or plan they wrote, approved, or picked by name, such as "do 14". An unattended run leaves any other item in the domain undone and raises a decision asking whether to carry it out, with the item blocked by it, as `Decisions` in `practices/agenda.md` describes, so the user approves its intent first. A session halts at the first open question, a choice the approved intent leaves open, and puts it to the user as `practices/decisions.md` directs. Where someone other than the user holds the decision, the user hands it on, because a session only ever reaches its own user.
- **Delegated** - each open question is an agent-owned decision under `practices/decisions.md`: the session makes it without asking, even with the user present, and logs it for veto where `Decided without asking` in `practices/decisions.md` keeps a record, naming the domain with `agent-dashboard call add --domain`, as `Calls` in `practices/agenda.md` describes. A call recorded without one gets its domain with `agent-dashboard call edit C<n> --domain <domain>`.
- **Autonomous** - the same, but the user chose to spend no attention on the domain, not even a veto. `call add --domain` still records each call that filter keeps, and the dashboard keeps it out of the Calls tab's count and default list, reachable under a filter. Its decisions stay out of the `Decided without asking` the dashboard renders on a report, and out of the one a report file writes without the dashboard.

Answering a decision, a veto list included, stays the user's whatever the `Review` row says, as `Veto lists` in `practices/agenda.md` describes, and so does accepting or vetoing a call.

An `Adjacent` row's repository is one that `doc/maintainer/references.md` lists. A change there, needed before or after one here, becomes a user task naming the repository, because the work lands outside this repo, and the row's authority governs the decisions about it made here.

## Writing the doc
Start a new doc from `practices/governance/template.md`, which an edit to either doc puts in context. Delete a row the project lacks, repeat a `<component>` or `<repository>` row once for each, and replace the `<DEFINE HERE>` placeholder with what ships a change in this project, such as a merge into the default branch or a published version. A project may rewrite a description to narrow or widen its domain.

Write the tracked doc for any reader who meets it, human or agent: the author, a contributor, a contributor's agent, or an agent gathering information, whatever tool or vendor drives it. So it names no tool, vendor, or file of this configuration, and its preamble keeps the level definitions whole. A personal doc keeps only the rows it overrides.

Another developer's agent never sees this file or the session-start hook, only the files its own tool loads, such as a tracked root `AGENTS.md`. So where the repo tracks one, it carries this line, which `/tidy` checks for:

```
- `doc/maintainer/governance.md`: read before working on this project. It sets how much authority an AI agent holds in each domain, and so when an agent must stop and hand a decision to a human.
```
