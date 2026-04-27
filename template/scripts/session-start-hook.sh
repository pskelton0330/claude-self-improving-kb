#!/bin/bash
# Claude Code SessionStart hook — prime project sessions with the matching system page.
#
# When a new Claude Code session opens in a folder under KB_PROJECTS_ROOT, this hook
# looks up the corresponding wiki/systems/<slug>.md page and injects its full
# content as additional context. Claude starts the session already knowing the
# system's architecture, integrations, known issues, and every linked lesson —
# the "never twice" machinery works before the first mistake can be made.
#
# Mapping: walks up from cwd, trying each directory's name (lowercased,
# spaces/underscores → dashes) against wiki/systems/<slug>.md. Uses the first match.
#
# Revert: remove this hook's entry from ~/.claude/settings.json.

set -e

# shellcheck disable=SC1091
source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/_lib.sh"

input=$(cat)

parse() {
  echo "$input" | env python3 -c "import json,sys; print(json.load(sys.stdin).get('$1',''))" 2>/dev/null || echo ""
}

cwd=$(parse cwd)

# Scope: only project work sessions, not the vault itself, not elsewhere.
kb_in_scope "$cwd" || exit 0

# Walk up from cwd toward KB_PROJECTS_ROOT, looking for a matching system page.
systems_dir="$KB_VAULT/wiki/systems"
dir="$cwd"
system_page=""
while [ "$dir" != "$KB_PROJECTS_ROOT" ] && [ "$dir" != "/" ] && [ -n "$dir" ]; do
  base=$(basename "$dir")
  slug=$(echo "$base" | tr '[:upper:]' '[:lower:]' | tr ' _' '-')
  candidate="${systems_dir}/${slug}.md"
  if [ -f "$candidate" ]; then
    system_page="$candidate"
    break
  fi
  dir=$(dirname "$dir")
done

# No match → exit silently. No prime for this session.
[ -z "$system_page" ] && exit 0

# Build the additional-context payload and emit as SessionStart hook output.
export SYSTEM_PAGE="$system_page"
export KB_VAULT
env python3 <<'PYEOF'
import json
import os
import re
from pathlib import Path

system_page = Path(os.environ["SYSTEM_PAGE"])
vault = Path(os.environ["KB_VAULT"])
lessons_dir = vault / "wiki" / "lessons"
WIKILINK_RE = re.compile(r"\[\[([^\]|#]+)(\|[^\]]+)?\]\]")

page_content = system_page.read_text()

# Pull every dated-slug wikilink mentioned on the page — those are the
# lessons the system references.
lessons_referenced = set()
for m in WIKILINK_RE.finditer(page_content):
    target = m.group(1).strip()
    if re.match(r"^\d{4}-\d{2}-\d{2}", target):
        if (lessons_dir / f"{target}.md").exists():
            lessons_referenced.add(target)

lines = [
    f"# Session-start prime: {system_page.stem}",
    "",
    f"You opened a Claude Code session in a folder matching **{system_page.stem}**. The canonical engineering wiki page for this system is inlined below — treat it as ground truth for architecture, integrations, known issues, and lessons. Read the referenced lesson files (listed at the end) before troubleshooting anything that looks similar to a known incident.",
    "",
    "---",
    "",
    page_content.strip(),
    "",
    "---",
    "",
]

if lessons_referenced:
    lines.extend([
        f"## Lessons relevant to this system ({len(lessons_referenced)})",
        "",
        "Paths to read if current work touches any of these:",
        "",
    ])
    for l in sorted(lessons_referenced, reverse=True):
        lines.append(f"- `{vault}/wiki/lessons/{l}.md`")
    lines.append("")

additional = "\n".join(lines)

print(json.dumps({
    "hookSpecificOutput": {
        "hookEventName": "SessionStart",
        "additionalContext": additional,
    }
}))
PYEOF
