# Customizing

The template is opinionated but every part is plain text — fork freely.

## Common changes

### Change the lesson schema

Edit `<vault>/CLAUDE.md` — specifically the `### lessons/*.md` frontmatter block and the body section list. Whatever you put there is the contract Claude reads when capturing.

Common additions:
- `priority:` field for "fix this in next sprint" tracking
- `gh_issue:` linking to a GitHub issue
- `assignee:` if you collaborate

If you change the body sections (e.g. add `## Tests added`), also update `.claude/commands/lesson.md` so manual `/lesson` matches.

### Change the symptom-retriever sensitivity

Edit `<vault>/scripts/symptom-lesson-retriever.sh`. Knobs:

- `MATCH_THRESHOLD` — minimum unique keyword hits to surface a lesson (default 2).
- `MAX_RESULTS` — how many lessons to surface per prompt (default 4).
- `WEIGHT_TITLE` — multiplier for keyword hits in lesson titles (default 3).
- `WEIGHT_SECTION_HEADING` — multiplier for hits in `## Symptom` or `## Root cause` (default 2).
- `STOPWORDS` — words to drop from the prompt before keyword matching.
- `SYMPTOM_PATTERNS` — regex list that triggers retrieval. Loosen if you want it firing more.

### Change what counts as "meaningful work" for the Stop hook

Edit the Python block in `lesson-capture-hook.sh`. Currently any `Edit`/`Write`/`MultiEdit` on a project file counts. You could:

- Require N edits before firing
- Skip if all edits are to test files
- Require a non-empty diff (compare before/after)

### Change the projects scope

Edit `<vault>/.kb-config.sh`:

```sh
KB_PROJECTS_ROOT="$HOME/code"
```

Hooks immediately respect the new scope — no restart needed.

You can also have multiple roots by editing `kb_in_scope()` in `_lib.sh` to check against an array.

### Disable a hook without uninstalling

Remove just that hook's entry from `~/.claude/settings.json`. The script stays in the vault, ready to re-enable.

### Per-system primer overrides

The SessionStart hook matches by lowercase-kebab folder name. If your folder is `My Project` it'll look for `wiki/systems/my-project.md`. If you want a different mapping (e.g. monorepo with subfolders), edit the directory walk in `session-start-hook.sh` to use a different mapping function.

## Adding a new hook

Drop the script in `<vault>/scripts/`, source `_lib.sh` at the top:

```sh
#!/bin/bash
set -e
source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/_lib.sh"

input=$(cat)
parse() { echo "$input" | env python3 -c "import json,sys; print(json.load(sys.stdin).get('$1',''))" 2>/dev/null || echo ""; }
cwd=$(parse cwd)
kb_in_scope "$cwd" || exit 0

# your logic here
```

Then add it to `~/.claude/settings.json` under the appropriate hook event.

## Adding a new slash command

Drop a `.md` file in `<vault>/.claude/commands/`. Frontmatter:

```yaml
---
description: One-line description shown in the slash menu
argument-hint: <optional positional arg description>
---
```

Body is the prompt sent to Claude when the user invokes `/your-command`. Same as the existing four — read those for examples.

## Adding a different memory tier

The three-layer model (raw / wiki / hot) is a default, not a constraint. If you want a fourth tier — e.g. an "ephemeral" layer that auto-expires after 30 days — add the directory, document its rules in `CLAUDE.md`, and add a cron-driven expiry script in `scripts/`.

## Multi-user vaults

The vault is git-tracked. To share with a team:

- Push the vault to a private remote.
- Each user clones, runs `install.sh` pointing at the shared remote, edits `.kb-config.sh` for their local projects root.
- Lesson commits flow through the remote — auto-pull on the SessionStart hook if you want everyone always-current.

Watch for: `hot.md` size will grow faster with multiple contributors. Tighten the promotion criterion or run `/wiki-lint` more often.

## Different LLM stacks

The hooks talk to Claude Code via its hook API (`additionalContext`, `decision: block`). If you want this for a different agent harness, you'd need to:

- Replace the JSON output format with whatever your harness expects.
- Adjust scope-gating if your harness exposes different env vars.
- Keep the slash commands as-is — they're just prompts.

The vault structure and capture logic are LLM-agnostic. Only the hook plumbing is Claude Code-specific.
