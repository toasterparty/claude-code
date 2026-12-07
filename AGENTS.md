# claude-code

Source of truth for a personal Claude Code configuration: an online backup that also deploys to every machine the user works on.

**Number-one pitfall:** a prompt about "my CLAUDE.md", "my settings", or "my language rules" means the tracked copy under `claude-code/` in this repo, never the live file in `~/.claude/` (or `$CLAUDE_DIR`). The live files are regenerated from this repo on every install.

Layout:
- `claude-code/` - the deployed payload, mirrored into the Claude Code home directory: `CLAUDE.md`, `settings.json`, `languages/`, `practices/`, `hooks/`, `output-styles/`, `skills/`, `deploy/`
- `test/` - not deployed; each hook has a `.sh`/`.ps1` runner pair asserting both twins against one shared `*-cases.tsv`. Run both runners after any edit to a hook - the two twins must decide identically. A `.sh`-only script under `practices/` gets a `.sh` runner alone
- `install.sh` / `install.ps1` - idempotent bootstrap: install or update Claude Code, then run `deploy/update-config` at the commit `main` points at
- `claude-code/deploy/` - `update-config` downloads the repo archive at a commit and runs that archive's own `deploy-config`, which replaces every top-level entry of `claude-code/` wholesale by rename under a lock, key-merges `settings.json` (tracked keys win), and stamps the commit into `<claude home>/.deployed-commit`

On a fresh session start, the session-start hook compares that stamp against `main` and runs the deployed `update-config` when they differ, so a push reaches every machine at its next session start, effective the session after. Deployment logic always runs from the commit being deployed, so a new `settings.json` placeholder ships together with the `deploy-config` that resolves it.

Update the language file list in `claude-code/CLAUDE.md` (the code rule under `AI Rules`) and the rows of `claude-code/hooks/guidance-triggers.tsv` whenever a file directly under `claude-code/languages/` is added or removed. The table also lists every guidance file a path triggers, so a change to such a trigger goes there, with the matching entry under `Guidance files` in `CLAUDE.md` keeping only the triggers no path shows.
