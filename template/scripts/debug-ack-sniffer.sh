#!/bin/bash
# Claude Code UserPromptSubmit hook — debug-acknowledgment sniffer.
#
# Fires on every user prompt in project sessions (under KB_PROJECTS_ROOT,
# excluding the vault itself). Looks for the "you-just-fixed-it" pattern:
#   - Current user prompt contains a positive-fix acknowledgment
#   - Recent transcript shows debugging friction + multiple edits to the same file
#
# When both signals present, injects additionalContext asking Claude to
# consider an autonomous lesson capture before responding. Non-blocking.
#
# Revert: remove the UserPromptSubmit hook entry for this script from ~/.claude/settings.json.

set -e

# shellcheck disable=SC1091
source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/_lib.sh"

input=$(cat)

parse() {
  echo "$input" | env python3 -c "import json,sys; print(json.load(sys.stdin).get('$1',''))" 2>/dev/null || echo ""
}

cwd=$(parse cwd)
prompt=$(parse prompt)
transcript_path=$(parse transcript_path)

kb_in_scope "$cwd" || exit 0
[ -z "$prompt" ] && exit 0
[ ! -f "$transcript_path" ] && exit 0

export PROMPT_TEXT="$prompt"
export TRANSCRIPT_PATH="$transcript_path"
export KB_PROJECTS_ROOT KB_VAULT

decision=$(env python3 <<'PYEOF'
import json, os, re
from pathlib import Path

prompt = os.environ.get("PROMPT_TEXT", "").lower()
transcript = Path(os.environ.get("TRANSCRIPT_PATH", ""))
projects_root = os.environ["KB_PROJECTS_ROOT"]
vault = os.environ["KB_VAULT"]

POSITIVE = [
    r"\bit works\b", r"\bit worked\b", r"\bnow works\b", r"\bnow working\b",
    r"\bthat works\b", r"\bthat worked\b", r"\bthat fixed\b",
    r"\byou fixed\b", r"\bfixed it\b", r"\bfixed the bug\b",
    r"\bthat did it\b", r"\bperfect\b", r"\bgot it working\b",
    r"\bnice work\b", r"\bgood job\b", r"\byou got it\b",
    r"\bit's working\b", r"\bthank you\b", r"\bgreat, it\b",
]

NEGATION_PREFIXES = [
    "not ", "no ", "never ", "doesn't ", "didn't ", "did not ", "does not ",
    "isn't ", "is not ", "won't ", "wasn't ", "aren't ",
]

pos_match = None
for p in POSITIVE:
    m = re.search(p, prompt)
    if m:
        pos_match = m
        break
if not pos_match:
    print("SKIP")
    raise SystemExit

prefix_region = prompt[max(0, pos_match.start() - 25) : pos_match.start()]
if any(neg in prefix_region for neg in NEGATION_PREFIXES):
    print("SKIP")
    raise SystemExit

FRICTION = [
    "still not", "still doesn't", "still won't", "still fails",
    "doesn't work", "does not work", "not working", "isn't working",
    "still broken", "still stuck", "still seeing", "same issue",
    "same problem", "same error", "same thing", "same behavior",
    "hard to", "really hard", "can't get", "cannot", "no luck",
    "tried that", "tried it", "didn't work", "did not work",
    "nope", "still no",
]

file_edit_counts = {}
friction_hits = 0
try:
    lines = transcript.read_text().splitlines()
    for line in lines[-40:]:
        try:
            entry = json.loads(line)
        except Exception:
            continue
        msg = entry.get("message", {}) or {}
        role = msg.get("role", entry.get("type", ""))
        content = msg.get("content", [])
        if isinstance(content, str):
            if role == "user":
                low = content.lower()
                for f in FRICTION:
                    if f in low:
                        friction_hits += 1
                        break
        elif isinstance(content, list):
            for block in content:
                btype = block.get("type")
                if btype == "tool_use":
                    name = block.get("name", "")
                    if name in ("Edit", "Write", "MultiEdit"):
                        path = block.get("input", {}).get("file_path", "")
                        if path and path.startswith(projects_root) and not path.startswith(vault):
                            file_edit_counts[path] = file_edit_counts.get(path, 0) + 1
                elif btype == "text" and role == "user":
                    low = block.get("text", "").lower()
                    for f in FRICTION:
                        if f in low:
                            friction_hits += 1
                            break
except Exception:
    pass

multi_edit_file = any(n >= 2 for n in file_edit_counts.values())
debugging_arc = multi_edit_file or friction_hits >= 1

if debugging_arc:
    print("NUDGE")
else:
    print("SKIP")
PYEOF
)

[[ "$decision" != "NUDGE" ]] && exit 0

cat <<EOF
{"hookSpecificOutput": {"hookEventName": "UserPromptSubmit", "additionalContext": "[debug-ack-sniffer] The user's message looks like a positive acknowledgment of a fix, and the recent conversation shows a debugging arc (multiple edits to the same file OR prior friction signals like 'still doesn't work'). Before composing your response: apply the acknowledgment-triggered capture rule from ${KB_VAULT}/CLAUDE.md — if the fix had a non-obvious cause, capture a lesson in ${KB_VAULT}/wiki/lessons/ (with symptom/root cause/fix/prevention/references), append to wiki/index.md + wiki/log.md, commit + push, and mention the capture in your response. Skip if the fix was trivial (typo, one-liner, no surprising cause). This nudge is non-blocking; you decide whether a lesson is warranted."}}
EOF
