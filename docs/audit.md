# Audit

The third pillar of the system. Capture writes lessons; recall surfaces them; **audit prunes them.** Without it, the wiki accumulates junk over time and the symptom-retriever's signal-to-noise degrades.

## What it checks

`scripts/audit-lessons.py` runs deterministic checks (no LLM) over every file in `wiki/lessons/`:

- **Frontmatter integrity** — required fields present (`type`, `date`, `severity`, `systems`, `promoted_to_hot`).
- **Body sections** — required sections present and non-empty (`## Symptom`, `## Root cause`, `## Fix`, `## Prevention`, `## References`).
- **Body length** — flag if total body < 200 chars (probably a stub).
- **Duplicates** — SHA-1 of normalized body. Flag any two lessons with the same content.
- **Orphan check** — count inbound wikilinks across the whole wiki (excluding `log.md`). Zero inbound = orphan.
- **Broken outbound wikilinks** — every `[[target]]` in a lesson must resolve to a file somewhere in the vault.
- **hot.md references** — every dated-slug wikilink in `hot.md` must resolve to an existing lesson file.

## Three classifications

| Class | Action | Criteria |
|---|---|---|
| **JUNK** | auto-deleted | Triple-fail: broken frontmatter AND empty body AND orphan |
| **SUSPECT** | flagged in report, kept | One issue present; needs human review |
| **OK** | no findings | passes all checks |

The triple-fail bar for auto-delete is intentionally strict — false positives are worse than false negatives here. Most cleanup is the human reviewing the suspect list at their own pace.

## Output

A report at `wiki/audit-reports/YYYY-MM-DD.md` with the summary + findings. The runner script (`audit-lessons.sh`):

1. Runs the audit.
2. If anything changed, appends a `wiki/log.md` entry.
3. Commits with a message like `audit: 2026-04-26 — 0 deleted, 3 suspect, 0 hot issues`.
4. Pushes if a remote is configured (silent if not).

## Scheduling

The installer offers to set this up automatically:

- **macOS**: writes a LaunchAgent to `~/Library/LaunchAgents/com.kb.lesson-audit.plist`, loads it via `launchctl`. Runs Sundays at 10am local time. Logs to `/tmp/kb-audit.log`.
- **Linux**: prints a cron line for you to add via `crontab -e`. Same schedule.

If you skipped that step during install, you can still set it up manually:

### macOS

```sh
sed -e "s|{{VAULT}}|/path/to/your/vault|g" -e "s|{{HOME}}|$HOME|g" \
  scheduler/com.kb.lesson-audit.plist.template > ~/Library/LaunchAgents/com.kb.lesson-audit.plist
launchctl load ~/Library/LaunchAgents/com.kb.lesson-audit.plist
```

### Linux

```sh
crontab -e
# add:
0 10 * * 0 /bin/bash /path/to/your/vault/scripts/audit-lessons.sh >> /tmp/kb-audit.log 2>&1
```

## Running it manually

You don't need a scheduler — you can run it on demand:

```sh
bash <vault>/scripts/audit-lessons.sh
```

Same behavior: writes a report, commits if anything changed, pushes if remote.

## Disabling

### macOS

```sh
launchctl unload ~/Library/LaunchAgents/com.kb.lesson-audit.plist
rm ~/Library/LaunchAgents/com.kb.lesson-audit.plist
```

### Linux

`crontab -e` → delete the line.

## Customizing

Edit `scripts/audit-lessons.py`. Common knobs near the top:

- `REQUIRED_FRONTMATTER` — set of frontmatter keys every lesson must have.
- `REQUIRED_BODY_SECTIONS` — required `## ...` headings.
- The 200-char threshold for "very short body" (search for `200`).
- The triple-fail logic in `audit_one()` — relax or tighten the auto-delete criterion.

The report template at the bottom of `main()` is plain string assembly — easy to add new sections.
