# Governance
This document defines how much authority agentic LLM agents (i.e. AI) hold in each domain of this project. It applies to all agents of everyone who works on the project regardless of what tool or vendor drives the agent.

A decision that spans domains takes the least authority among them, and a row for one component or repository overrides the general row. Where it is unclear which domain a decision falls in, it takes the least authority among the candidates, and the agent raises the ambiguity when it reports its work done, so this document can be clarified.

Governance, meaning this document and the instructions the repository gives agents, holds at most **Supervised** authority. No row, default, or other document raises it, because an agent that could change these files on its own could grant itself any authority.

## Definitions

| Level | What an agent may do |
| --- | --- |
| **None** | Humans make every judgment and do every task in the domain. An agent asked for such a task does not do it. It gives the human the exact command to run, or a non-destructive diff, draft, or steps to follow. |
| **Supervised** | Humans make every judgment. An agent may carry out a well-scoped plan or offer suggestions, but it halts at the first unknown it meets and hands that to a human. An unknown is any choice the approved intent leaves open, even between equally good options, and halting stops only the work that depends on it. A human approves every change before it *exists*, though approving its intent is enough. An agent told to "make the function return false if any of its parameters is null" or to "refactor the boilerplate the functions in this file share" may carry it out without showing a human the result first. |
| **Delegated** | Humans own the judgment, but an agent may settle open decisions itself during execution. |
| **Autonomous** | An agent may make judgments without consulting anyone, and has full discretion over how the domain's tasks are done. |

A level is a ceiling: it limits what an agent may settle alone, and never forbids it from asking a human first.

A domain with no row or a blank cell is **Supervised**, whatever default the human directing the agent set elsewhere.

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
| Review | | Checking a finished change before it ships, and approving or rejecting it, whatever authority the change's own domain holds |
| Implementation | | Code structure, names inside a component, tuning constants, and other code choices no other row covers |
| Implementation: `<component>` | | The same, for one component governed apart from the rest |
| Adjacent: `<repository>` | | Changes this project needs in a parent, child, or sibling repository |

## Best Practices
- Where a task crosses domains of different authority levels, split it so each agent works at one level: hand each part to its own agent, such as a subagent, rather than have one agent switch rules partway through. An agent holding one level's rules for its whole run is less likely to carry one level's freedoms into another's domain.
