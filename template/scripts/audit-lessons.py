#!/usr/bin/env python3
"""
Lesson audit — deterministic checks over wiki/lessons/.

No LLM. Designed to run unattended via LaunchAgent (macOS) or cron (Linux).

Classification:
  JUNK    — auto-delete. Triple-fail: broken frontmatter + empty body + orphan.
  SUSPECT — flag in report. One issue present; needs human review.
  OK      — no findings.

Writes a report to wiki/audit-reports/YYYY-MM-DD.md.
Returns JSON summary on stdout for the runner script.

Vault path is derived from this script's location (assumed: <vault>/scripts/audit-lessons.py).
"""

import hashlib
import json
import re
import sys
from collections import defaultdict
from datetime import datetime
from pathlib import Path

VAULT = Path(__file__).resolve().parent.parent
LESSONS = VAULT / "wiki" / "lessons"
HOT = VAULT / "hot.md"
REPORTS = VAULT / "wiki" / "audit-reports"

REQUIRED_FRONTMATTER = {"type", "date", "severity", "systems", "promoted_to_hot"}
REQUIRED_BODY_SECTIONS = {"Symptom", "Root cause", "Fix", "Prevention", "References"}

FRONTMATTER_RE = re.compile(r"^---\n(.*?)\n---\n(.*)$", re.DOTALL)
SECTION_RE = re.compile(r"^##\s+(.+?)\s*$", re.MULTILINE)
WIKILINK_RE = re.compile(r"\[\[([^\]|#]+)(\|[^\]]+)?\]\]")


def parse_frontmatter(text):
    m = FRONTMATTER_RE.match(text)
    if not m:
        return None, text
    fm_block, body = m.group(1), m.group(2)
    fm = {}
    for line in fm_block.split("\n"):
        if ":" in line and not line.startswith(" "):
            k, _, v = line.partition(":")
            fm[k.strip()] = v.strip()
    return fm, body


def section_contents(body):
    """Return {section_name: content_length_chars}"""
    sections = {}
    current = None
    buf = []
    for line in body.split("\n"):
        m = SECTION_RE.match(line)
        if m:
            if current:
                sections[current] = len("\n".join(buf).strip())
            current = m.group(1)
            buf = []
        else:
            buf.append(line)
    if current:
        sections[current] = len("\n".join(buf).strip())
    return sections


def body_hash(body):
    normalized = re.sub(r"\s+", " ", body).strip().lower()
    return hashlib.sha1(normalized.encode()).hexdigest()[:12]


def find_inbound_links(slug, all_files):
    """Count inbound wikilinks to a slug across all wiki files."""
    count = 0
    for f in all_files:
        try:
            txt = f.read_text()
        except Exception:
            continue
        for m in WIKILINK_RE.finditer(txt):
            target = m.group(1).strip().rstrip(".md")
            if target == slug:
                count += 1
    return count


def audit_one(path, all_wiki_files, body_hashes):
    """Return (classification, list_of_findings) for one lesson."""
    findings = []
    try:
        text = path.read_text()
    except Exception as e:
        return "JUNK", [f"unreadable: {e}"]

    fm, body = parse_frontmatter(text)

    # Frontmatter checks
    if fm is None:
        findings.append("no frontmatter block")
    else:
        missing = REQUIRED_FRONTMATTER - set(fm.keys())
        if missing:
            findings.append(f"frontmatter missing fields: {sorted(missing)}")

    # Body checks
    sections = section_contents(body)
    missing_sections = REQUIRED_BODY_SECTIONS - set(sections.keys())
    if missing_sections:
        findings.append(f"body missing sections: {sorted(missing_sections)}")
    empty_sections = [s for s, n in sections.items() if s in REQUIRED_BODY_SECTIONS and n < 10]
    if empty_sections:
        findings.append(f"sections effectively empty: {empty_sections}")

    # Total body content
    if len(body.strip()) < 200:
        findings.append(f"body very short ({len(body.strip())} chars)")

    # Duplicate detection
    h = body_hash(body)
    body_hashes[h].append(path.name)
    if len(body_hashes[h]) > 1:
        findings.append(f"duplicate body hash with {body_hashes[h][:-1]}")

    # Orphan check — a lesson is "truly orphan" only if it's not referenced
    # anywhere, including the MOC (index.md). If it's in index.md it's
    # discoverable; that's enough. Log.md is excluded (append-only audit trail).
    slug = path.stem
    inbound = find_inbound_links(slug, [f for f in all_wiki_files if f.name != "log.md"])
    is_orphan = inbound == 0
    if is_orphan:
        findings.append("orphan (not in MOC, not linked from any wiki page)")

    # Broken wikilinks FROM this lesson
    for m in WIKILINK_RE.finditer(body):
        target = m.group(1).strip()
        if target in ("hot.md", "hot"):
            continue
        matches = list(VAULT.glob(f"**/{target}.md"))
        if not matches:
            findings.append(f"broken wikilink: [[{target}]]")

    # Classification
    frontmatter_broken = fm is None or (fm and (REQUIRED_FRONTMATTER - set(fm.keys())))
    body_empty = len(body.strip()) < 200 or len(missing_sections) >= 3
    if frontmatter_broken and body_empty and is_orphan:
        return "JUNK", findings
    if findings:
        return "SUSPECT", findings
    return "OK", findings


def check_hot_references(hot_path, lessons_dir):
    """Check hot.md wikilinks to lesson files still resolve."""
    issues = []
    try:
        hot_text = hot_path.read_text()
    except Exception:
        return issues
    for m in WIKILINK_RE.finditer(hot_text):
        target = m.group(1).strip()
        if re.match(r"^\d{4}-\d{2}-\d{2}", target):
            if not (lessons_dir / f"{target}.md").exists():
                issues.append(f"hot.md references missing lesson: [[{target}]]")
    return issues


def main():
    today = datetime.now().strftime("%Y-%m-%d")
    if not LESSONS.exists():
        print(json.dumps({"status": "error", "msg": "lessons dir missing"}))
        return 1
    REPORTS.mkdir(exist_ok=True)

    all_wiki = list((VAULT / "wiki").rglob("*.md"))
    body_hashes = defaultdict(list)

    results = {"JUNK": [], "SUSPECT": [], "OK": []}
    for path in sorted(LESSONS.glob("*.md")):
        cls, findings = audit_one(path, all_wiki, body_hashes)
        results[cls].append({"file": path.name, "findings": findings})

    hot_issues = check_hot_references(HOT, LESSONS)

    # Delete JUNK
    deleted = []
    for item in results["JUNK"]:
        target = LESSONS / item["file"]
        if target.exists():
            target.unlink()
            deleted.append(item["file"])

    # Write report
    report_path = REPORTS / f"{today}.md"
    lines = [
        f"# Lesson audit — {today}",
        "",
        f"Automated deterministic audit. See `scripts/audit-lessons.py`.",
        "",
        "## Summary",
        f"- Total lessons scanned: {sum(len(v) for v in results.values()) + len(deleted)}",
        f"- **Deleted (JUNK)**: {len(deleted)}",
        f"- Flagged (SUSPECT): {len(results['SUSPECT'])}",
        f"- Clean (OK): {len(results['OK'])}",
        f"- hot.md reference issues: {len(hot_issues)}",
        "",
    ]

    if deleted:
        lines.append("## Deleted (junk — empty body + broken frontmatter + orphan)")
        for name in deleted:
            lines.append(f"- `{name}`")
        lines.append("")

    if results["SUSPECT"]:
        lines.append("## Suspect (flagged for review — NOT deleted)")
        for item in results["SUSPECT"]:
            lines.append(f"### `{item['file']}`")
            for f in item["findings"]:
                lines.append(f"- {f}")
            lines.append("")

    if hot_issues:
        lines.append("## hot.md issues")
        for issue in hot_issues:
            lines.append(f"- {issue}")
        lines.append("")

    if not deleted and not results["SUSPECT"] and not hot_issues:
        lines.append("## Nothing to do")
        lines.append("All lessons pass structural checks. No action taken.")
        lines.append("")

    report_path.write_text("\n".join(lines))

    summary = {
        "date": today,
        "deleted": deleted,
        "suspect_count": len(results["SUSPECT"]),
        "ok_count": len(results["OK"]),
        "hot_issues": hot_issues,
        "report": str(report_path),
    }
    print(json.dumps(summary, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
