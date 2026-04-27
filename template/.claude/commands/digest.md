---
description: Process everything new in raw/inbox and raw/ into the compiled wiki
---

# /digest — compile new raw sources into the wiki

The user has dropped one or more items into `raw/inbox/` (or other `raw/` subfolders).
Your job: sort, ingest, and update the wiki. This is the only command that does bulk LLM compilation.

## Steps

1. **Enumerate unprocessed items.**
   - `ls raw/inbox/` — anything here is unprocessed.
   - Also check `raw/.ingest-ledger` (if it exists) for items in category folders marked pending.
   - If nothing is pending, say so and stop.

2. **Classify each item by type:**
   | Heuristic                                          | Kind      | Destination          |
   |----------------------------------------------------|-----------|----------------------|
   | `.md` with frontmatter `source:` URL               | article   | `raw/articles/`      |
   | `.md` with no source URL, prose-like               | note      | `raw/articles/`      |
   | `.pdf`                                             | paper     | `raw/papers/`        |
   | directory with `.git` or code files                | codebase  | `raw/codebases/`     |
   | `.txt` / `.jsonl` session log                      | session   | `raw/incidents/`     |
   | image (`.png`, `.jpg`, `.svg`)                     | asset     | `raw/assets/`        |

3. **Show the user the classified batch** as a list. Ask: _"Ingest all (a) / select (s) / cancel (c)?"_

4. **For each approved item, ingest according to kind:**

   - **article / note** → read the file, produce `wiki/sources/<kebab-slug>.md` with:
     - frontmatter per CLAUDE.md schema (type: source, source_kind: article, raw_path, tags)
     - a 150-300 word summary
     - extracted entities → new or updated `wiki/entities/*.md`
     - extracted concepts → new or updated `wiki/concepts/*.md`
     - wikilinks to any existing `wiki/systems/*` or `wiki/components/*` the content touches
   - **paper** → same as article but longer summary (200-500 words) and capture method/results/claims sections if academic.
   - **codebase** → **do NOT create a page per file.** Produce one `wiki/components/<name>.md` (or `wiki/systems/<name>.md` if it's end-to-end) covering: what it is, architecture sketch, key files/entrypoints, known issues. If the repo is huge, sample README + top-level structure, don't try to read everything.
   - **session log** → propose lessons (do not auto-file) — hand off to `/lesson` workflow.
   - **asset** → just move to `raw/assets/`, no wiki entry unless referenced from an article ingest.

5. **After all ingests in the batch:**
   - Update `wiki/index.md` — append new entries under the right section.
   - Run a quick unlinked-mention scan on newly-created pages against existing page titles and wrap matches in `[[ ]]`.
   - Append one `wiki/log.md` line per batch: `## [YYYY-MM-DD] digest | N items: ...`
   - Move processed files from `raw/inbox/` into their destination folders.
   - Mark them processed in `raw/.ingest-ledger`.

6. **Show the user a summary** of what was created and moved. End.

## Rules

- Never write to `raw/` except to MOVE files between subfolders during sort. Never edit the content of a raw file.
- If a source contradicts an existing wiki page, flag it — do not silently overwrite. Create a `wiki/decisions/` entry if resolution is nontrivial.
- Ingest is read-heavy. For codebases, read strategically (READMEs, package manifests, entrypoints) rather than every file.
- Budget: if more than 15 items are pending, propose processing in batches of 5-10 so the user can review between.
