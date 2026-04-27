---
description: Recompile one system page from its live source in raw/projects/
argument-hint: <system-name>
---

# /refresh-system — recompile a system page from live source

Usage: `/refresh-system <system-name>` — e.g. `/refresh-system my-app`

The target is `wiki/systems/<system-name>.md`. Its source of truth is a symlink (or multiple) in `raw/projects/` pointing at the live project directory.

## Steps

1. Check that `raw/projects/<system-name>` exists (as a symlink or directory).
   - If not, ask the user to either:
     - create the symlink: `ln -s "/path/to/your/project" raw/projects/<system-name>`
     - or tell you which existing symlink maps to this system.

2. **Read strategically** from the live source:
   - Any `CLAUDE.md`, `README.md`, or `ARCHITECTURE.md` at the root.
   - Top-level folder structure (one level deep).
   - Package manifests (`pyproject.toml`, `package.json`, `requirements.txt`, etc).
   - Recent entries from `wiki/lessons/` and `wiki/decisions/` that reference this system.

3. **Check the existing `wiki/systems/<name>.md`** (if present).
   - Preserve user hand-edits (anything between `<!-- user: -->` markers).
   - Note what's changed since last refresh (`last_refreshed:` in frontmatter).

4. **Produce a new system page** structured as:
   ```
   ---
   type: system
   name: ...
   status: active | paused | retired
   last_refreshed: YYYY-MM-DD
   source_paths: [...]
   ---

   ## What it is
   ## Architecture
   ## Key files / entrypoints
   ## Integrations
     - X → [[x]]
     - Y → [[y]]
   ## Known issues / open work
   ## Related lessons
     - [[YYYY-MM-DD-...]] ...
   ## Related decisions
     - [[YYYY-MM-DD-...]] ...
   ## Deployment state
   ```

5. **Show the diff** (old vs new system page). Ask: _"Apply? (y / edit / no)"_

6. On `y`:
   - Write the file.
   - Append `wiki/log.md`: `## [YYYY-MM-DD] refresh-system | <name>: <what changed>`
   - Update `wiki/index.md` Systems section if this is a new system.

## Rules

- Never modify anything under `raw/projects/<name>/` — that's a symlink to live work.
- Don't overclaim. If the live source has a CLAUDE.md, prefer quoting/summarizing it over fabricating architecture.
- Keep the page under ~300 lines. Overflow belongs in separate lessons/decisions pages that this one links to.
- If the system spans multiple repos, list all source paths in frontmatter.
