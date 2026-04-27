---
description: Structural and semantic checks over the wiki; propose fixes
---

# /wiki-lint — health check the wiki

Run structural checks first (cheap, deterministic), then semantic checks (LLM-driven, more selective). Propose every change; apply nothing without approval.

## Structural checks (run all, non-LLM where possible)

1. **Broken wikilinks.** Scan every wikilink in the wiki, verify each target resolves to a file (or alias). List broken ones.
2. **Orphan pages.** Pages in `wiki/` with zero inbound wikilinks. (Except `index.md`, `log.md`.)
3. **Missing frontmatter.** Pages without the required `type:` field.
4. **Duplicate filenames across subfolders.** E.g. `entities/foo.md` and `people/foo.md`.
5. **Stale `last_refreshed:`** on system pages (>60 days).
6. **Empty stubs** — pages <200 bytes of prose.
7. **Inconsistent filename casing** (not lowercase-kebab-case).

## Semantic checks (sample, don't exhaustively LLM the whole wiki)

8. **Unlinked mentions.** Scan prose for bare references to page titles that should be wikilinked.
9. **Contradictions.** Sample 5 random systems; for each, read the page + linked lessons and flag any factual conflicts.
10. **Concepts mentioned 3+ times without their own page.** Propose creating one.
11. **Lessons that should be promoted to `hot.md`.** Cross-cutting, severity >= high, not already promoted.
12. **hot.md size check.** Report line count and byte count. Flag if > 2KB — propose demoting oldest/narrowest entries to `wiki/lessons/`.

## Output

Produce a ranked report:

```
# Wiki lint report — YYYY-MM-DD

## Critical (broken structure)
- [ ] broken link in `wiki/systems/foo.md` → `[[nonexistent-page]]`
- [ ] `wiki/lessons/2026-03-12-something.md` missing `type:` frontmatter

## Recommended (cleanup)
- [ ] orphan: `wiki/concepts/x.md` (no inbound links)
- [ ] hot.md is 2.4KB — propose demoting: ...

## Suggestions (judgment calls)
- [ ] "concept X" mentioned in 4 sources, no page exists — create `wiki/concepts/x.md`?
```

Ask the user which to fix: _"Apply all critical (a) / pick (p) / report only (r)?"_

On approval, apply the fix AND append to `wiki/log.md`: `## [YYYY-MM-DD] lint | <N> fixes: <summary>`

## Rules

- Never delete a page without explicit approval. Stale/empty pages get flagged, not removed.
- Never modify `raw/`.
- If a fix is ambiguous, skip it and report it as a suggestion rather than applying guesswork.
