# Governance
A project may carry a tracked `doc/maintainer/governance.md`, which sets the agent authority in each domain of the project, so the user hears only about the domains they kept. The user may also keep a personal doc of the same form, to govern their own agents in a repo whose tracked doc they do not set, or that has none: each of its rows replaces the tracked doc's row for the same domain, except that no doc raises `Governance` above Supervised, and the rest of the tracked doc still applies. In a project on the agent-dashboard the user edits it there, where no session can, so a session asked for a change gives them the rows to enter. Elsewhere it is an untracked `.agent/governance.md`. Both docs are opt-in: create or change one only when the user asks, because a session that wrote one would be granting authority to itself.

Read the levels before deciding anything. The session-start hook loads both docs, so a session usually holds them already. A domain left without a row or with a blank cell is Supervised, and where the project tracks a governance doc, that holds whatever default the user set elsewhere. A repo with neither doc follows `practices/decisions.md` alone, except in a domain the user set a level for on the agent-dashboard. In a project on the agent-dashboard, `practices/dashboard/governance.md` adds to all of this.

A level is a ceiling: it caps what an agent may settle alone, and an agent may always ask instead. The user: "Delegation is not a rule forbidding agents from acting as supervised at their discretion. The rules only forbid acting more freely than the governance level permits."

The doc's own preamble defines its levels, for readers who never see this file, and governs where the two differ. The bullets below add only what each level means for this configuration's records and decisions:
- **None** - a command the session hands the user is one they can paste with the `!` prefix, so it runs in the session. Work the session would otherwise do unasked is left as open work for the user, and the work that needs it waits on it.
- **Supervised** - an approved intent is one the user gave or accepted: their request, or a plan or piece of open work they wrote, approved, or picked by name. An unattended run leaves anything else in the domain undone and raises the question whether to carry it out, so the user approves its intent first. A session halts at the first open question, a choice the approved intent leaves open, and puts it to the user as `practices/decisions.md` directs. Where someone other than the user holds the decision, the user hands it on, because a session only ever reaches its own user.
- **Delegated** - each open question is an agent-owned decision under `practices/decisions.md`: the session may make it without asking, and logs it for veto, naming its domain, where `Decided without asking` in `practices/decisions.md` keeps a record. While it can still ask upfront, before the work starts, it asks a design question the user may have an opinion on.
- **Autonomous** - the session makes each open question's decision itself. The user chose to spend no attention on the domain, not even a veto, so asking is rare and its decisions stay out of a report's `Decided without asking`.

Answering a decision and accepting or vetoing a call stay the user's, whatever the `Review` row says.

An `Adjacent` row's repository is one that `doc/maintainer/references.md` lists. A change there, needed before or after one here, is left as open work for the user naming the repository, because the work lands outside this repo, and the row's authority governs the decisions about it made here.

## Writing the doc
Start a new doc from `practices/governance/template.md`: Read it first. Delete a row the project lacks, repeat a `<component>` or `<repository>` row once for each, and replace the `<DEFINE HERE>` placeholder with what ships a change in this project, such as a merge into the default branch or a published version. A project may rewrite a description to narrow or widen its domain.

Write the tracked doc for any reader who meets it, human or agent: the author, a contributor, a contributor's agent, or an agent gathering information, whatever tool or vendor drives it. So it names no tool, vendor, or file of this configuration, and its preamble keeps the level definitions whole. A personal doc keeps only the rows it overrides.

Another developer's agent never sees this file or the session-start hook, only the files its own tool loads, such as a tracked root `AGENTS.md`. So where the repo tracks one, it carries this line:

```
- `doc/maintainer/governance.md`: read before working on this project. It sets how much authority an AI agent holds in each domain, and so when an agent must stop and hand a decision to a human.
```
