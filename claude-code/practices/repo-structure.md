# Repo structure
Design every repo for a new developer on a freshly installed OS that has only git and the default shell (bash on Linux and macOS, PowerShell on Windows). Count every step on their path from `git clone` to a running project, and cut steps until only the unavoidable remain: typically one bootstrap that puts `make` on the machine, then `make install`. Any other prerequisite (a language runtime, a package manager, a compiler) is installed by the project's own idempotent script, never by README prose the developer has to follow by hand, because prose steps drift out of date and get skipped.

## Layout
Create each entry only once it has real content. Never scaffold a placeholder file, an empty directory, a `.gitkeep`, or a stub doc, because an empty slot tells the reader nothing and goes stale unnoticed.
```
README.md                      what it is, how to install and run it
Makefile                       the developer interface, or a fac.py instead: see Makefile below
tools/*.sh, tools/*.ps1        scripts too long for a Makefile recipe
build/                         every generated file, ignored by its own .gitignore
doc/user/*.md                  using the project
doc/maintainer/*.md            working on the project
doc/maintainer/references.md   related repositories and more
doc/maintainer/governance.md   agent authority in each domain, opt-in: see practices/governance.md
.vscode/extensions.json        recommended editor extensions
.agent/AGENTS.md               agent instructions, untracked
```

## Docs
- Keep `README.md` to what the thing is and how to build and run it. Anything longer moves to `doc/user/` or `doc/maintainer/`, with a link from the README.
- `doc/maintainer/references.md` lists the repositories this one relates to, created once the first one exists. It is the first place an agent looks for what it can clone into `.agent/git/` to answer a question about another repo, such as how a client calls this server's API, so every row carries the exact clone URL:

| Repository | Clone URL | Relationship |
| --- | --- | --- |
| `app-client` | `https://github.com/org/app-client.git` | Calls this server's REST API |

- Agent instructions go in an untracked `.agent/AGENTS.md`. Starting a green-field project counts as the user asking for it. Whether a repository also tracks a root `AGENTS.md` is the user's call alone, so never create one or move instructions into it unasked. Keep it to references: each line names a tracked doc under `doc/` and when to read it, plus the few facts only an agent needs. Knowledge a human maintainer would also need goes in the tracked doc, so one copy serves both readers and none drifts.

## Ignore files
- Ignore only what the project actually generates, never a template's boilerplate list.
- Prefer several small `.gitignore` files, each in the directory whose contents it ignores, over one broad root file: a scoped file cannot accidentally hide a same-named file elsewhere in the tree, and it moves or disappears with its directory.
- `build/` ignores itself: the recipe that creates it also writes `build/.gitignore` containing `*`, so the root needs no entry.
- In `.vscode/`, track only `extensions.json`, the recommended extensions every developer should get. Settings, launch configs, and everything else are per-developer and stay untracked through `.vscode/.gitignore`:
```
*
!.gitignore
!extensions.json
```
- Claude Code refuses an agent's write into `.vscode/`, as into every folder it protects (`.git/`, `.cargo/`, `.devcontainer/`, `.claude/`, and others), and no permission rule or hook clears that. Stage the file in `.agent/scratch/` and hand over the copy as the `!` rule in `CLAUDE.md` describes. Never route the write through a script that slips it past the check.

## Makefile
Every project gets a top-level Makefile as its developer interface, or a `fac.py` instead where the user asked for one or one already exists, never both: a few memorable, hand-typed targets that hide the language, framework, and buildsystem. Keep it simple enough to read as introductory documentation. Before writing it, read `languages/make.md`, or `languages/fac-py.md` for a `fac.py`, where `fac` replaces `make` in every command this file gives.
- Targets expose intent (`install`, `run`, `test`, ...), not implementation.
- CI/CD invokes make targets, never the recipe commands directly.
- `make install` is idempotent: rerunning it on a set-up machine changes nothing, and rerunning it on a half-set-up one finishes the job.

Use these target names:
```sh
make install   # one-time project setup
make run       # run in the foreground (this shell)
make start     # start in the background (restart if already running)
make stop      # stop the backgrounded application, if running
make logs      # tail the backgrounded application's log, if running
make test      # non-mutating gate: format check, static analysis, unit + integration tests
make format    # apply formatting fixes in place (dev convenience; CI runs test, never this)
make upgrade   # bump all dependencies to latest
make clean     # erase all generated files
```
