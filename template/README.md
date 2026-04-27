# Engineering Knowledge Base

LLM-maintained engineering knowledge base. Goal: **never learn the same lesson twice.**

Start at `wiki/index.md` for the full map of content, or `hot.md` for always-loaded gotchas.

## Quick start

1. Open this folder in Obsidian as a vault (optional — gives you backlinks + graph view).
2. Open a Claude Code session **inside this folder** to use the slash commands below.

## Slash commands

| Command | What it does |
|---------|--------------|
| `/lesson` | Capture the current session's fix as a durable lesson. Autonomous — files directly. |
| `/digest` | Compile everything new in `raw/inbox/` into `wiki/`. Sorts by type. |
| `/refresh-system <name>` | Recompile one system page from its live symlinked source in `raw/projects/`. |
| `/wiki-lint` | Structural + semantic health check. Reports and proposes fixes. |

## Folder map

```
raw/         you own this — LLM never writes here
  inbox/     drop zone (anything)
  articles/  web clippings
  papers/    PDFs
  codebases/ cloned reference repos
  projects/  SYMLINKS to your project folders
  incidents/ raw incident notes
  assets/    images
wiki/        LLM owns this
  index.md   map of content
  log.md     append-only op log
  sources/   one per ingested raw source
  entities/  people, companies, products
  concepts/  reusable ideas (protocols, patterns)
  systems/   end-to-end systems
  components/reusable pieces
  lessons/   "never learn twice" entries
  decisions/ ADRs
  runbooks/  step-by-step procedures
  people/    collaborators
  reference/ indexes of external material
outputs/     slide decks, charts, exports
scripts/     helpers
hot.md       <2KB always-loaded gotchas
CLAUDE.md    schema — the load-bearing doc
```

## Rules

- **Never write to `raw/`.** Period. The LLM only edits `wiki/`, `outputs/`, `hot.md`.
- **Every wiki change is logged** to `wiki/log.md`.
- **Git everything** — `git log` is the undo button.
- `hot.md` stays small. Detail lives in `wiki/lessons/` and `wiki/components/`.

## What this KB is not

- Not the auto-memory at `~/.claude/projects/.../memory/` (that's user preferences).
- Not a live replica of your project folders.
- Not a research wiki (that would be a separate vault).
