# Ownership
A project may carry `doc/maintainer/ownership.md`, a table naming who holds each role in the project, so that each decision goes to the owner of its role and the user hears only about the roles they kept. The doc is opt-in: create or change it only when the user asks, because a session that wrote one would be granting authority to itself. In a repo that has one, read it before deciding anything. The session-start hook loads it into context, so a session there usually holds it already.

An owner is a person or team, or a Claude model: `Fable`, `Opus`, or `Sonnet`, ranked Fable above Opus above Sonnet. A person is named by their git `user.name`, so a session tells its own user from anyone else by `git config user.name`. A decision falls in the row whose note covers it, and a row for one component or repository wins over the general row. Its owner then decides who makes it:
- **The user** - the user decides, as `practices/decisions.md` directs.
- **A model at or below the session's own** - an agent-owned decision under `practices/decisions.md`: the session makes it without asking, even with the user present, and logs it with the alternative given up, so the user can veto it.
- **A model above the session's own** - the session raises it instead of deciding: an agenda item tagged with that model rather than `User Decision`, with the work that needs it `blocked by` it, so a session at or above that model takes it up. The doc already chose the model, so the tag judges nothing, and the agenda's rule against tagging above one's own model does not apply.
- **Another person** - a `User Task` naming the person and the decision, for the user to hand on, with the work that needs it `blocked by` it.

Where the table lacks the role, or its row names no owner, the user decides, as in a project without the doc. A decision spanning rows with different owners goes to the user if they hold one of them, else to another person, else to the highest model, because one question costs less than a reversal. A role decides who makes its decisions, never who may do its work: asked to change a component another person implements, a session still does the work and hands that person the component's decisions.

A `Review` row held by a model hands that model the agenda's review items for controversial changes. Each carries the model's tag and resolves once a session at or above that model, other than the one that made the change, has reviewed it and fixed or raised what it found, so that session's review report is the evidence the item needs, where a review report otherwise is not. A review item that exists for the user stays theirs: one for a change the user contested or showed interest in, and the one listing a run's agent-owned decisions for their veto.

An `Adjacent` row names a repository as `doc/maintainer/references.md` does, which carries its clone URL and how it relates, so the row adds only who owns it. A change here that needs a change there, before or after, becomes a `User Task` naming the repository and its owner, because the work lands outside this repo.

An orchestrator keeps standing in for the user on its subagents' questions in user-held roles, as `/orchestrate` describes, and routes the rest as above.

## Template
Name one owner per row, delete a row nobody holds, and repeat a `<component>` or `<repository>` row once for each. A note says what its role decides. A project may rewrite one to narrow or widen the role, and its own note then governs.

| Role | Owner | Notes |
| --- | --- | --- |
| Project | | What the project is for, its scope, and its license |
| Architecture | | Structure across components, the interfaces between them, and technology choices |
| Design | | Behavior a user, client, or operator observes: a public interface, a format, a message |
| Documentation | | What the README and the docs under `doc/` say, and how they are laid out |
| Management | | Priorities, the agenda's order, and the scope of each piece of work |
| Toolchain | | Build system, dependencies, and CI/CD |
| Releases | | Versions, when to release, and release notes |
| Implementation | | Code structure, names inside a component, tuning constants, and other code choices no other row covers |
| Implementation: `<component>` | | The same, for one component owned apart from the rest |
| Review | | Approving an implementation change before it counts as done |
| Adjacent: `<repository>` | | Changes this project needs in a parent, child, or sibling repository |
