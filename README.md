# Toaster's Claude Code Setup

If I don't have agentic LLM setup in this particular way, I end up spending more energy fixing the output than I save on development effort. This setup is built upon a foundational preference for executing a few ambitious/expensive prompts a week instead of the more common "conversational" approach to agentic AI. That shit frustrates me.

This repository has two purposes: (1) Online backup of my agentic LLM configuration. (2) Streamline deployment of updates to this configuration across my many installation instances.

The scripts provided by this repository handle the following (idempotently):
- Installation of Claude Code
- Upgrading of Claude Code
- Adding of Claude Code to PATH
- Updating the contents of the user-space claude directory (default: `~/.claude/`) with the files in `claude-code/`

> Note: Install scripts replace everything in `~/.claude/` that shares a name with an entry of `claude-code/`, including the whole `skills/`, `hooks/`, and `output-styles/` directories, and overwrite the settings this repository tracks in `settings.json`.

After the first install, the config keeps itself current: each new Claude Code session checks `main` and deploys any newer commit, which takes effect from the following session.

## Usage

### Linux/MacOS (Bash)

```sh
curl -fsSL https://claude.toaster.foo/install.sh | bash
```

### Windows (PowerShell)

```sh
irm https://claude.toaster.foo/install.ps1 | iex
```

### Remote Control Server (Headless Linux)

Runs `install.sh`, then serves a directory to claude.ai/code and the Claude app through a systemd user service that survives reboots. Every session started from the cloud runs in that directory. Repeat with another `--dir` to serve more repos. Logging in takes a terminal the first time.

```sh
curl -fsSL https://claude.toaster.foo/start-server.sh | bash -s -- --dir ~/git/repo
```

`--uninstall` removes the service for one `--dir`, or every one when `--dir` is omitted. Login, workspace trust, and linger stay in place.

```sh
curl -fsSL https://claude.toaster.foo/start-server.sh | bash -s -- --uninstall [--dir ~/git/repo]
```

## Sharing skills

`tools/export-skills.sh` turns skills into standalone folders for someone without this configuration. Each folder carries the shared rules it reads, and every skill it names is exported beside it. It refuses to overwrite a folder it did not write.

```sh
bash tools/export-skills.sh --skill consult orchestrate refine --out ~/shared-skills
```

The export fails, naming the file and line, wherever a source file points at something a peer lacks, such as a file it does not carry or the dashboard. Reword the source so a peer can skip the sentence, or add a replacement to `REPLACEMENTS` in the script.

## Other tips

- Set a cron job to `claude --model haiku --effort low -p "hi"` 4 times at day 5h05m apart to help optimize your session limits.
