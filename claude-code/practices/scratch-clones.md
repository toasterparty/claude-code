# Scratch clones
A scratch clone lives in `<repo>/.agent/git/<name>/`. It is yours: every local git command is allowed there.

Use a clone, never `git worktree add`, even for another branch of the same repo. A worktree writes refs and metadata into the user's `.git`, which the user then has to review. A clone touches nothing of theirs.

## Creating
- Name the clone `<repo>-<ref>`, such as `server-main` or `server-pr-123`, so two refs of one repo never collide and a later session can tell what is checked out without inspecting it.
- Clone from the origin URL (`git remote get-url origin`) for remote branches and PRs, the repo path for local-only ones, and the URL listed in the repo's docs for a related repository, starting with `doc/maintainer/references.md` where it exists.
- Clone shallow: `--depth 1`, plus `--branch <ref>` when known. A local source path needs a `file://` URL for `--depth` to apply. Deepen only when a question needs history.
- Use `--filter=blob:none` instead when the question spans history or many refs (blame, log, bisect).
- Add `--recurse-submodules --shallow-submodules` when the clone has to build.
- A GitHub PR has no branch to pass to `--branch`. Clone the default branch shallow, then `git -C .agent/git/<name> fetch --depth 1 origin pull/<n>/head` and `git -C .agent/git/<name> switch --detach FETCH_HEAD`. GitLab names the ref `merge-requests/<n>/head`.

## Using
- Run every git write as `git -C .agent/git/<name> <command>` with no other option. The hook recognizes only that form, so `cd .agent/git/<name> && git checkout x` is still denied.
- Before reading an existing clone, `fetch --tags` and then `reset --hard @{u}`, so no decision rests on an outdated commit. Prefer the reset to `pull`, which can refuse to merge in a shallow clone. Where the clone holds unapplied work, as `Lifetime` below defines it, another session may need it: make a clone of your own.

## Trees in use
Before the first edit in a checkout other than the session's own, run `git status --short` and `git branch --show-current` there. Changes you did not make, or a branch your change does not belong on, mean the user or another session is using it: make the change in a clone, and hand over a patch, as `Deliverables` in `practices/agent-dir.md` describes, with the command that applies it. Edit in place where the user said the tree is free.

A job that starts hours later names its branch or commit, and never reads what is checked out when it starts.

## Lifetime
`rm -rf` a clone that held a change once its patch is applied, because nothing else can tell that it was. Leave any other clone for the next session to reuse: one untouched for 14 days is deleted, by the dashboard's runner in a project on the agent-dashboard and by `/tidy` elsewhere.

A clone that holds unapplied work is never deleted that way: uncommitted changes, untracked files included, a stash, or a commit that was not fetched from a remote.

Leave every `.agent/git/dashboard-*` clone alone unless the dashboard started your session in it: the dashboard owns it (a prepared change's scratch clone) and deletes it once the change is applied or rejected.
