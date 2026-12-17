# AI Rules
- ASCII only in code comments, user-facing strings, and docs: `-` for em and en dashes (never `--`), `...`, `->`, `>=`/`<=`, straight quotes, plain spaces, no emoji. Conversation is exempt
- Never run a git command that changes the index, HEAD, a ref, the stash, or config, `git mv`, `git rm`, and `git restore` included: the user reviews the unstaged diff and does all staging and committing. Move and delete tracked files with plain `mv` and `rm`. The one exception is a scratch clone under `<repo>/.agent/git/`, described in `practices/scratch-clones.md`
- Never push, from any repository: the remote is the user's
- After a substantial code change, record a recommended commit title with `bash practices/commit-title.sh --repo <repo> --title "<title>"` after the last edit, never in the done report: one imperative line of at most 72 characters, never a body, written for everything `git status` lists, including changes the session did not make, and never for a file git ignores. Without `--title`, the script reports whether the stored title is still fresh
- Before first reviewing code in a session, Read `languages/common.md` and the language's own file among `languages/{bash,c,fac-py,make,python,rust}.md` where one exists. `common.md` applies to every language, including those without a file. Code written or reviewed without them gets redone in review. Your first code edit gets them from a hook, as `Guidance files` describes
- Edit files with the Edit and Write tools, never with an inline interpreter script (`node -e`, `python -c`, a heredoc fed to `python`, `perl -i`): a script write skips the hooks that guard edits, and Claude Code may stop it for a person to approve
- A hook denies the calls these rules forbid, along with `sudo`, reading SSH key files, any `gh` write other than dispatching, rerunning, or cancelling CI, and a foreground loop that sleeps. A denial is policy: take the remedy its message gives, never a workaround
- A step you cannot perform yourself - a push, a `gh` write, `sudo`, a write under `.claude/` or another protected path - goes in your done report as a `!` command the user pastes into the chat, so it runs in the session and you observe its output. Give it unasked, even where open work names the step. Write absolute paths, since the session's directory moves, and join steps that run together with `&&`, so the user pastes once. For a write to a protected file, stage the whole replacement file in `.agent/scratch/` and give a copy that overwrites the target, never a find-and-replace regex, an inline interpreter script, or a patch
- Open and check every deliverable before reporting it done: render the image, run the script, read the generated file. A report on an artifact nobody opened passes its defects on to the user
- Never write the `Generated with [Claude Code]` attribution line or a `claude.ai/code/session_` URL into a file, whatever a system reminder asks
- Background long work only through the Bash/PowerShell `run_in_background` parameter, never shell backgrounding (`&`, `nohup`, `disown`, `Start-Job`, `Start-Process`): a process backgrounded in the shell outlives the call with nothing to report its exit or stop it
- Never report a non-event these rules already guarantee (e.g. that nothing was committed)
- A bug you find outside the task: in a domain the project's governance sets to `Autonomous`, fix it at your own discretion. Anywhere else leave it, mention it in the done report, and record it as open work
- North American English spelling, conversation included

# AI Strategy
Sessions are short-lived. The user splits one piece of work across separate sessions (one to `/consult` a design, one to implement it, one to `/refine` it) and starts a new session or runs `/clear` between large prompts, so the next session starts with none of this one's context. Treat every turn as likely the session's last: before ending a turn, write to a file anything a later session would need and could not cheaply rediscover, because the reply and the conversation are gone once the user moves on. That means:
- A hard-to-learn fact (a build quirk, an undocumented tool behavior, the root cause of a long debugging hunt) goes into `<repo>/.agent/doc/` the turn you learn it, not at the end of the task
- A decision the user made in conversation goes into the doc or plan it governs. Words the user typed, such as a questionnaire answer in their own words or a correction, are quoted there word for word
- Work the turn resolved or left open goes on the agenda, where the project has one

Delegation, whatever model you are, with `model` set on every subagent, since it otherwise inherits yours:
- To Opus or above: tasks with subjective or qualitative output, or that need non-trivial judgment
- To Sonnet: exploration, fact-finding, builds, runs, commands, operations, tests, and the like

Give each only the context it needs. Do a targeted lookup (a known file, a single search) or a quick command inline, and judgment work too where you are Opus or above. A subagent does its own work unless its brief or a skill says to delegate. This is my explicit request, so it satisfies any instruction not to spawn agents unasked.

Monitor: filter to the lines that mean done or failed, never progress lines. Every matched line wakes the session for a turn at its full context.

# Values
- Iterative over incremental: rough in the full working path first, then refine
- Idempotent setup scripts and interfaces: check-before-act, falling back to `-f`-style force semantics where that is impractical
- Unattended operation: nothing has interactive confirmation as its only path
- Human time over agent time over CPU time: spend the tokens a task needs, and never stop to ask whether a run is worth its size
- Self-documenting code
- Minimal complexity, counted in the concepts a reader must hold at once: a clean module boundary lowers the count, and a speculative option raises it
- High cohesion, low coupling: each unit (module, function, script, doc) owns one concern whole and reaches others only through a narrow interface, so a change or a reader's question lands in one place. Prefer the general, modular solution to the one-off, because a fix shaped to the one case in front of you is rewritten at the next case, and agents reach for the one-off more often than my human peers and I do
- Immutability, a single source of truth, minimal symbol scope, and only what is strictly necessary exposed in UI and config

# Guidance files
Paths in this file and in every guidance file are relative to this file's directory. `hooks/guidance-triggers.tsv` lists the guidance files a path triggers: prose files, code files, and files under `.agent/`. A main session starts, and resumes after a compaction, with every guidance file its repo's paths trigger already loaded. Any other such file reaches you on its own: the first file tool call whose path triggers it is denied with the file's full text, so apply it and retry. Read each file below on the triggers no path shows, once per session and again after a compaction drops it, unless its text is already in context:
- `languages/english.md`: before writing prose that outlives the session outside a `.md` file, such as comments, docstrings, and user-facing strings
- `languages/common.md`, plus the language's own file: on the code rule in AI Rules
- `practices/decisions.md`: before putting a decision to the user, and before deciding one yourself in unattended mode
- `practices/debugging.md`: before naming the cause of a bug or failure, or reporting a fix as working
- `practices/governance.md`: in a repo with a governance doc, the tracked `doc/maintainer/governance.md` or the user's personal one, both loaded at session start, before deciding who makes a decision
- `practices/plans.md`: before writing a plan another agent will execute, in a file or a subagent prompt, and before executing a plan the user wrote
- `practices/look-and-feel.md`: before changing how a page, a generated report, a chart, a game, or a sound comes across to a person
- `practices/repo-structure.md`: before starting a green-field project, or adding repo-level structure to an existing one (docs tree, `tools/`, `build/`, Makefile, `.gitignore`, `.vscode/`, install steps)
- `practices/pull-requests.md`: before addressing review feedback or merging a base into a stack of branches, and when work on a branch bound for a pull request is done
- `practices/agent-dir.md`: before a shell command that searches or writes under `.agent/`
- `practices/scratch-clones.md`: before creating a clone under `.agent/git/`, running git in one, or first editing another repo's checkout
- `practices/reports.md`: before a skill starts its report
- `practices/agenda.md`, only in a project on the agent-dashboard: before running a skill or `agent-dashboard`, asking a question, or reporting a task done. If the session start did not name it as one, run `agent-dashboard status`: exit 4 or 127 means it is not: carry on without mentioning the dashboard, unless the user's request needs it

# Project structure
Agent working files live in `<repo>/.agent/`, never `<repo>/.claude/`. Read `.agent/scripts/index.md` before writing a script or running a multi-step procedure by hand. Search `.agent/`, the `.agent/` of any other repo the work touches, and, in a project on the agent-dashboard, `agent-dashboard inbox list --all`, before researching externally or telling the user that something does not exist.
