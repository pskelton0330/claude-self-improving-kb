# claude-self-improving-kb

> **⚠️ Superseded and archived.** This project's ideas now live in
> **[persistent-context-harness](https://github.com/pskelton0330/persistent-context-harness)**,
> which is actively maintained. Start there.
>
> The successor covers everything this repo did — lesson capture, session
> priming, recall before debugging, and the weekly audit — and adds:
>
> - **semantic retrieval** over a vector index, because keyword scoring
>   false-positives badly on generic technical words
> - **Codex as well as Claude Code**, running the *same* hook files so their
>   recall cannot drift apart
> - a **weekly review driven by an agent CLI** rather than a pinned local model,
>   which fails soft and stays broken when a model tag is renamed
> - a **portable config layer**, so it installs on a machine that isn't the
>   author's
> - **tests** for hooks, config parsing, and shell/Python parity
>
> This repository is kept read-only for reference. It is not maintained, and its
> install instructions are known to be out of date.

---

> A self-improving knowledge layer for Claude Code. Goal: **Claude never has to learn the same lesson twice.**

When you fix a non-trivial bug or hit a surprising config gotcha during a Claude Code session, this system captures the lesson autonomously and re-injects it into future sessions before you re-debug. After a few weeks of use, your assistant stops repeating the same mistakes.

## What you get

Four hooks + four slash commands + a weekly auto-audit + a strict schema, all wrapped around a plain-text vault you own.

### Three pillars

1. **Capture** — Stop hook + ack-sniffer write lessons autonomously after meaningful work.
2. **Recall** — SessionStart hook primes with system pages; symptom-retriever surfaces matching lessons before Claude re-debugs.
3. **Audit** — weekly cron/LaunchAgent runs deterministic checks, deletes junk, flags suspects. Keeps the wiki from rotting.

### Hooks

| Hook | Fires on | What it does |
|---|---|---|
| **SessionStart** | every new session | Looks up `wiki/systems/<folder-name>.md` for the project you opened. Injects it as context so Claude already knows the system's quirks. |
| **Stop** | end of any turn that edited project files | Autonomously evaluates whether the work warrants a lesson. Files it directly. Once per session. |
| **UserPromptSubmit (ack-sniffer)** | every prompt | If you said "it works" after a debug arc, nudges Claude to capture before responding. |
| **UserPromptSubmit (symptom-retriever)** | every prompt | If you reported a problem, scores all prior lessons by keyword overlap and surfaces the top matches as context — *before* Claude re-debugs. |

### Slash commands

| Command | Purpose |
|---|---|
| `/lesson` | Manual lesson capture. Same flow as the autonomous hook. |
| `/digest` | Process anything you dropped into `raw/inbox/` — articles, papers, reference codebases. |
| `/refresh-system <name>` | Recompile a system page from a live symlinked source. |
| `/wiki-lint` | Structural + semantic health check on the vault. |

### Weekly audit

`scripts/audit-lessons.py` runs deterministic checks (no LLM): broken frontmatter, missing body sections, orphan lessons, duplicate bodies, broken wikilinks, stale `hot.md` references. Auto-deletes triple-fail junk; flags suspects in a dated report under `wiki/audit-reports/`. Commits + pushes results. See [docs/audit.md](docs/audit.md).

## Three-layer model

```
raw/      ← you own this. LLM never writes here.
wiki/     ← LLM owns this. Curated, structured, wikilinked.
hot.md    ← always-loaded, <2KB. Universal gotchas only.
```

## Install

You can either run the installer yourself, or hand it to Claude Code.

### Option A — point Claude at it

In any Claude Code session, paste:

> Read `https://github.com/pskelton0330/claude-self-improving-kb/blob/main/INSTALL.md` and set this system up for me.

Claude will ask where you want the vault and where your projects live, then run the installer, patch your `~/.claude/settings.json`, and verify.

### Option B — DIY

```sh
git clone https://github.com/pskelton0330/claude-self-improving-kb.git
cd claude-self-improving-kb
bash install.sh
```

Follow the prompts. The installer prints a `settings.json` snippet at the end — paste it into `~/.claude/settings.json` (merging if you have existing hooks).

## Requirements

- macOS or Linux
- Bash 4+
- Python 3 on PATH (hooks use `env python3`)
- `realpath` on PATH (`brew install coreutils` on macOS if missing)
- Claude Code

## How to use it once installed

1. Symlink a project into the vault: `ln -s ~/code/my-app <vault>/raw/projects/my-app`
2. Open a Claude Code session inside the vault, run `/refresh-system my-app` to compile the first system page.
3. Open a session inside `~/code/my-app/` and start working normally.

That's it. The hooks do the rest.

- Sessions opened in any project under your projects root get primed with the matching system page (if one exists).
- After meaningful edits, Claude evaluates whether to file a lesson — autonomously.
- When you report a problem in a future session, prior lessons get surfaced before Claude starts debugging.

## Customizing

- **Different schema?** Edit `<vault>/CLAUDE.md` — that's the contract Claude reads. Add or remove frontmatter fields, change the lesson body sections, restructure folders.
- **Different scope?** Edit `<vault>/.kb-config.sh` to change `KB_PROJECTS_ROOT`.
- **Don't want one of the hooks?** Remove its entry from `~/.claude/settings.json`. Each is independent.
- **Want to add your own hook?** Drop it in `<vault>/scripts/`, source `_lib.sh` for vault discovery, add it to `settings.json`.

See `docs/architecture.md`, `docs/hooks.md`, `docs/audit.md`, and `docs/customizing.md` for deeper detail.

## License

MIT — see [LICENSE](LICENSE).

## Credits

Built by [@pskelton0330](https://github.com/pskelton0330) for use across a defense-tech engineering portfolio. Generalized and shared because the pattern works.
