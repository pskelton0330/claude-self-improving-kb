# INSTALL.md — instructions for Claude

You are reading this because the user said something like _"set up the self-improving KB system from `https://github.com/pskelton0330/claude-self-improving-kb`"_. Your job: install it cleanly, verify it works, and report back.

## What you're installing

A vault (directory) on the user's machine that becomes Claude's external long-term memory for engineering work. Four hooks plus four slash commands. Architecture is described in `README.md` and `docs/architecture.md` of this repo — read them if anything below is unclear.

## Steps

### 1. Confirm the install plan with the user

Ask **two** questions and wait for answers — don't guess defaults:

> 1. Where do you want the vault folder to live? (default: `~/kb`)
> 2. Where is your projects root — the parent folder under which the hooks should fire when you open Claude Code? (default: `~`, but ask — most users have a specific folder like `~/code` or `~/projects`)

Briefly explain what each is for before asking. Confirm both paths back before proceeding.

### 2. Run the installer

Clone (or assume already cloned) this repo, then run `install.sh`.

```
git clone https://github.com/pskelton0330/claude-self-improving-kb.git ~/.claude-self-improving-kb-src
bash ~/.claude-self-improving-kb-src/install.sh
```

The installer is interactive — it'll ask for the same two paths. Pass through the user's answers. It will:

- Copy the template to the vault path.
- Write `<vault>/.kb-config.sh` with the projects root.
- Initialize a git repo in the vault.
- Offer to add a `@<vault>/hot.md` import line to `<projects-root>/CLAUDE.md`. Accept on the user's behalf if they confirmed in step 1.
- Offer to install the **weekly audit scheduler** (LaunchAgent on macOS, prints a cron line on Linux). Default = yes; the audit is part of the live system. Skip only if the user explicitly declines.
- Print a `settings.json` snippet for the hooks.

### 3. Wire the hooks into `~/.claude/settings.json`

The installer prints a snippet but does NOT merge it (settings.json is precious). You merge it.

- Read `~/.claude/settings.json`. If it doesn't exist, write the snippet as-is.
- If it exists, merge the snippet's `hooks` keys into the existing `hooks` object. **Append to existing arrays, don't replace.** If the user already has a `Stop` hook configured (e.g. for notifications), add the lesson-capture hook as an additional entry alongside it — don't drop their existing one.
- Use the Edit/Write tools, not `jq`-via-bash, so the user can see the diff.

### 4. Optional: push the vault to a private GitHub repo

Ask the user if they want a remote. If yes:

```
gh repo create <username>/<vault-name> --private --source=<vault-path> --push
```

Skip if they don't want one — local git is fine.

### 5. Verify

The user should test it themselves, but you can sanity-check:

- Confirm `<vault>/CLAUDE.md`, `<vault>/hot.md`, `<vault>/wiki/index.md`, and `<vault>/scripts/*.sh` all exist.
- Confirm `<vault>/.kb-config.sh` has a non-empty `KB_PROJECTS_ROOT`.
- Confirm `~/.claude/settings.json` has all four hook entries pointing at `<vault>/scripts/*.sh`.
- Run `bash <vault>/scripts/_lib.sh` (sources cleanly, no output expected) to catch syntax errors.
- If the audit scheduler was installed on macOS, confirm with `launchctl list | grep com.kb.lesson-audit`. On Linux, confirm the user added the cron line.

Tell the user how to test for real:
> "Open a new Claude Code session inside one of your project folders (anything under your projects root). The session-start hook will silently look up `wiki/systems/<folder-name>.md` — none exist yet so nothing fires. Make an edit and end your turn — the Stop hook will run. Claude should evaluate whether the work warrants a lesson and tell you."

### 6. Report back

One short paragraph to the user covering:

- Where the vault lives
- What was added to `settings.json`
- Whether the project-root `CLAUDE.md` was patched
- Whether the weekly audit scheduler was installed
- A pointer to `<vault>/CLAUDE.md` for the schema
- A note that the system is now live for any session opened under the projects root

## Things to watch out for

- **Don't put the vault inside the projects root.** The hooks exclude the vault path automatically, but it's cleaner to keep them separate (e.g. vault at `~/kb`, projects at `~/code`).
- **Python 3 must be on PATH** — hooks use `env python3`. Check with `python3 --version`.
- **macOS: `realpath` requires coreutils** OR `bash` 4+. The hooks use `realpath` from PATH; if it's missing, install via `brew install coreutils`.
- **Existing settings.json with hooks**: don't clobber. Merge.
- **Don't run hooks against your own session for testing** — they're scoped to the projects root the user provides; if your CWD isn't under it, hooks exit silently (which is correct).

## After install — what the user actually does

- Drop a project's path into `<vault>/raw/projects/` as a symlink: `ln -s ~/code/my-app <vault>/raw/projects/my-app`
- Open a Claude Code session inside the vault, run `/refresh-system my-app` to compile the first system page.
- From now on, Claude sessions opened in `~/code/my-app/` get auto-primed with that page, and lessons captured during work auto-file back into the vault.
