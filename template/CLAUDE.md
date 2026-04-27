# {{KB_NAME}} — engineering knowledge base

This vault is an LLM-maintained engineering wiki. Its purpose:
**Claude never has to learn the same lesson twice.**

Every non-trivial fix, decision, system quirk, or runbook lives here so future sessions pick it up for free.

Start with `wiki/index.md` for the full map, or `hot.md` for always-loaded gotchas.

---

## Three-layer model

| Layer       | Path              | Who writes it                   | Mutability        |
|-------------|-------------------|---------------------------------|-------------------|
| **raw**     | `raw/`            | the user (drops files in)       | append-only; LLM **never** modifies |
| **wiki**    | `wiki/`           | Claude (via slash commands)     | LLM-owned         |
| **always-loaded** | `hot.md`    | Claude (via `/lesson` promote)  | small (<2KB), curated |

**Hard rule: never write to `raw/`. Never delete from `raw/`.** If a source is wrong, flag it in the compiled wiki page; leave the raw file alone.

---

## Folder map

```
raw/
  inbox/        drop zone — anything goes here; /digest sorts and compiles
  articles/     web clippings
  papers/       PDFs
  codebases/    external/reference repos (not your own work repos)
  projects/     SYMLINKS into your actual project folders — live references, never copies
  incidents/    raw incident notes before compilation
  assets/       images, diagrams
wiki/
  index.md      MOC — rewritten by /digest and /wiki-lint
  log.md        append-only operation log
  sources/      one page per ingested raw source
  entities/     people, companies, products, places
  concepts/     reusable ideas/methods (protocols, algorithms, patterns)
  systems/      one page per end-to-end system you work on
  components/   reusable components (libraries, services, hardware)
  lessons/      the "never learn twice" core — symptom / cause / fix / prevention
  decisions/    ADR-style: why we chose X over Y
  runbooks/     step-by-step procedures
  people/       collaborators
  reference/    indexes of external material
outputs/        slide decks, charts, exports
scripts/        small helpers
hot.md          always-loaded gotchas — keep under 2KB
```

---

## Slash commands

All live in `.claude/commands/`. Invoke from a Claude Code session opened in this vault.

- **`/lesson`** — capture the lesson from the current bug fix / incident. Structured entry in `wiki/lessons/`; promotes universal items to `hot.md`.
- **`/digest`** — process everything new in `raw/inbox/`. Routes by type: article → `wiki/sources/`, PDF → `wiki/sources/`, codebase → `wiki/systems/` or `wiki/components/`, session log → propose lessons.
- **`/refresh-system <name>`** — recompile one system page from its live symlinked source in `raw/projects/`. Use when a project has materially changed.
- **`/wiki-lint`** — structural + semantic checks: orphan pages, broken `[[links]]`, duplicate concepts, stale claims, contradictions. Proposes fixes; user approves.

---

## Wikilink conventions

- Always use `[[Page Name]]` — Obsidian resolves by filename.
- File names are lowercase kebab-case: `my-component.md`, `my-system.md`.
- Display text override when needed: `[[my-component|MyComponent]]`.
- Every entity/concept/component mentioned in 2+ sources gets its own page.
- On every ingest, scan new pages for unlinked mentions of existing page titles and wrap them in `[[ ]]`.

---

## Frontmatter schemas

### sources/*.md
```yaml
---
type: source
source_kind: article | paper | codebase | transcript | incident-note
title: ...
url: ...                # if applicable
author: ...
date: YYYY-MM-DD        # publication date
ingested: YYYY-MM-DD
raw_path: raw/articles/xyz.md
tags: [...]
---
```

### systems/*.md and components/*.md
```yaml
---
type: system | component
name: ...
status: active | paused | retired
last_refreshed: YYYY-MM-DD
source_paths:
  - /path/to/your/project
---
```

### lessons/*.md
```yaml
---
type: lesson
date: YYYY-MM-DD
severity: critical | high | medium | low
systems: [system-slug, ...]
promoted_to_hot: true | false
---

## Symptom
(what broke, how it presented)

## Root cause
(the underlying truth)

## Fix
(what we did)

## Prevention
(how to avoid it next time)

## References
- [[related-system]]
- raw/incidents/...
```

### decisions/*.md
```yaml
---
type: decision
date: YYYY-MM-DD
status: proposed | accepted | superseded
supersedes: ...
superseded_by: ...
---

## Context
## Options considered
## Decision
## Consequences
```

---

## Behavior rules for Claude

### When working in **this** vault:

1. Read `hot.md` and `wiki/index.md` first.
2. Before creating a new page, search for an existing one (`rg -l 'name' wiki/`) — don't duplicate.
3. Every wiki change gets a line in `wiki/log.md` with date and brief summary.
4. Never write to `raw/`. Never modify frontmatter the user set by hand.

### When working in **project sessions** (folders under your projects root, NOT this vault):

1. **`hot.md` is auto-loaded** via the project root's `CLAUDE.md` import. No action needed.

2. **Autonomously capture lessons after a non-trivial fix.** If you just resolved something that took more than ~15 minutes, hit a surprising config gotcha, a hardware quirk, or made a non-obvious architecture decision — **file the lesson directly. No approval prompt.** Write to `<KB_VAULT>/wiki/lessons/YYYY-MM-DD-<kebab-title>.md` per the schema above. If cross-cutting, also append a one-liner to `<KB_VAULT>/hot.md` with `promoted_to_hot: true` in frontmatter. Append a `wiki/log.md` line. Commit + push. Tell the user what was captured in one short sentence. Bias toward capture — lessons are one `git revert` away; misses are permanent. The Stop hook enforces this after turns with file edits.

3. **Acknowledgment-triggered capture (bypasses once-per-session cap):** When the user's message contains a positive fix-acknowledgment (`works`, `fixed`, `it works now`, `you got it`, `perfect`, `that worked`, `it's working`, `nice`) AND the recent turns show a debugging pattern (multiple Edits to the same file, earlier friction signals like `still`, `doesn't work`, `still broken`), **immediately capture a lesson before your next response**. Skip capture only if the fix was trivial (typo, rename, one-line tweak with no surprising cause). The UserPromptSubmit hook will inject a context nudge when this pattern is detected, but do not wait for it — act on the signal directly.

4. **Symptom-triggered recall (read lessons BEFORE debugging):** When the user reports a problem (phrases like `doesn't work`, `not working`, `broken`, `error`, `stopped`, `stuck`, `slow`, `why is/does`, etc.), the UserPromptSubmit hook scans `wiki/lessons/` and injects matching lessons as context. **Treat those matches as load-bearing.** Before making ANY code edit to diagnose: read the matched lessons, check whether the current symptom matches their Root cause, and if a lesson clearly applies, short-circuit to its Fix instead of re-debugging. If none of the matches actually apply, state that explicitly and proceed.

5. **Never commit wiki changes from a project session unless you opened that session in the vault itself.** Write-ops on the vault should happen in a session opened *inside* the vault — keeps git history clean.

---

## What this KB is **not**

- Not the auto-memory system at `~/.claude/projects/.../memory/` — that holds user preferences and collaboration style.
- Not a research wiki — if topic research is desired, start a separate vault.
- Not a live replica of your project folders — symlinks give read access; the compiled wiki is a distillation, not a mirror.
