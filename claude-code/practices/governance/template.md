# Governance
This document defines how much authority agentic LLM agents (i.e. AI) hold in each domain of this project. It applies to all agents of everyone who works on the project regardless of what tool or vendor drives the agent.

A decision that spans domains takes the least authority among them, and a row for one component or repository overrides the general row. Where it is unclear which domain a decision falls in, it takes the least authority among the candidates, and the agent raises the ambiguity when it reports its work done, so this document can be clarified.

## Definitions

Authority levels:
- **None** - Humans are responsible for all judgments and tasks in the domain. An agent asked to do such a task does not do it: it gives the human the exact command to run themselves, or a non-destructive diff, draft, or actionable steps to follow.
- **Supervised** - Humans are responsible for all judgments. Agents may execute a well-scoped plan or make suggestions, but always halt at the first unknown they meet and hand it to a human. An unknown is any choice the approved intent leaves open, even between equally good options, and halting stops only the work that depends on it. Every change is approved before it *exists*, though approving its intent is enough: an agent told to "make the function return false if any of its parameters is null" or to "refactor the boilerplate the functions in this file share" may carry it out without showing a human the result first.
- **Delegated** - Humans are responsible for judgment, but agents may settle open decisions themselves during execution.
- **Autonomous** - Agents may make judgments without consulting anyone, and have full discretion over how the domain's tasks are done.

Review, the check of a finished change before it ships, is a domain of its own: the Review row sets it, whatever authority the change's own domain holds.

Governance, this document and the instructions the repository gives agents, holds at most **Supervised** authority. No row, default, or other document raises it, because an agent that could change these files on its own could grant itself any authority.

Default authority level, for a domain with no row or a blank cell: **Supervised**

A change ships when `<DEFINE HERE>`.

## Domains

| Domain | Agent Authority | Description |
| --- | --- | --- |
| Project | | What the project is for, its scope, and its license |
| Governance | Supervised | This document, and the instructions the repository gives agents, such as an `AGENTS.md` |
| Architecture | | Structure across components, the interfaces between them, and the tech stack: languages, frameworks, and runtime dependencies |
| Design | | Behavior a user, client, or operator observes: a public interface, a format, a message, a log line or telemetry an operator reads |
| Documentation | | What the README and the docs under `doc/` say, and how they are laid out |
| Management | | Priorities, the order of work, and the scope of each piece of work |
| Toolchain | | Build system, development tools, and CI/CD |
| Releases | | Versions, when to release, and release notes |
| Deployment | | Where and when the project runs, the hosts and infrastructure config it runs on, and rollback |
| Testing | | What must be tested, the bar a change must pass to land, and the test infrastructure |
| Review | | Checking a finished change before it ships, and approving or rejecting it |
| Implementation | | Code structure, names inside a component, tuning constants, and other code choices no other row covers |
| Implementation: `<component>` | | The same, for one component governed apart from the rest |
| Adjacent: `<repository>` | | Changes this project needs in a parent, child, or sibling repository |

## Best Practices
- Where a task crosses domains of different authority levels, split it so each agent works at one level: hand each part to its own agent, such as a subagent, rather than have one agent switch rules partway through. An agent holding one level's rules for its whole run is less likely to carry one level's freedoms into another's domain.
