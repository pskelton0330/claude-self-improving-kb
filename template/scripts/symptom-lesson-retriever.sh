#!/bin/bash
# Claude Code UserPromptSubmit hook — symptom-triggered lesson retrieval.
#
# Reciprocal of debug-ack-sniffer.sh. The ack-sniffer fires when the user
# acknowledges a fix and nudges Claude to capture a lesson. This one fires
# when the user REPORTS a problem and injects matching prior lessons as
# context — so Claude applies prior prevention steps BEFORE re-debugging
# from scratch.
#
# Detection:
#   1. Scan the user's prompt for problem/symptom phrases.
#   2. Extract meaningful keywords from the prompt.
#   3. Score every wiki/lessons/*.md by keyword overlap.
#   4. If 1+ lessons score above threshold, emit their paths + matched terms
#      as additionalContext.
#
# Non-blocking — Claude decides whether to actually read the lessons.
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

kb_in_scope "$cwd" || exit 0
[ -z "$prompt" ] && exit 0

export PROMPT_TEXT="$prompt"
export LESSONS_DIR="$KB_VAULT/wiki/lessons"
export KB_VAULT

env python3 <<'PYEOF'
import json
import os
import re
from pathlib import Path

prompt = os.environ.get("PROMPT_TEXT", "").lower()
lessons_dir = Path(os.environ.get("LESSONS_DIR", ""))
vault = Path(os.environ["KB_VAULT"])

# Symptom signals — phrases that indicate the user is reporting a problem.
SYMPTOM_PATTERNS = [
    r"\bdoesn'?t work\b", r"\bnot working\b", r"\bbroken\b",
    r"\bfail(s|ed|ing)?\b", r"\berror(s|ed|ing)?\b", r"\bcrash(es|ed|ing)?\b",
    r"\bstuck\b", r"\bhang(s|ing)?\b", r"\bfreez(es|ed|ing)?\b",
    r"\bslow\b", r"\bwrong\b", r"\bunexpected\b",
    r"\bnot (\w{3,})ing\b",
    r"\bnot (connected|loaded|shown|drawn|responding|visible|updating|rendering|refreshing|applied|saved|working)\b",
    r"\bstopped? (working|updating|responding|moving|loading|refreshing|rendering)\b",
    r"\bstops? (working|updating|responding|moving|loading|refreshing|rendering)?\b",
    r"\bonly (\w+)s? (a tiny|a little|partially|briefly|once)\b",
    r"\btiny amount\b", r"\bjust a little\b",
    r"\bwhy (is|does|doesn'?t|won'?t|am|are|can'?t)\b",
    r"\bwhat'?s wrong\b", r"\bsomething'?s wrong\b",
    r"\bhow come\b",
    r"\bwon'?t (work|load|run|update|render|draw|refresh|connect|apply|save)\b",
    r"\bcan'?t (get|make|see|open|load|run|connect)\b",
    r"\bcannot\b",
    r"\bissue (with|in)\b", r"\bproblem (with|in)\b", r"\btrouble (with|in)\b",
    r"\bbug (in|with)\b", r"\bdebug\b", r"\btroubleshoot\b",
    r"\bno longer\b", r"\bused to work\b", r"\bworked before\b",
    r"\bhelp me fix\b", r"\bfix this\b", r"\bfigure out why\b",
]

if not any(re.search(p, prompt) for p in SYMPTOM_PATTERNS):
    raise SystemExit

if not lessons_dir.exists():
    raise SystemExit

STOPWORDS = set("""
a an the and or but if when where why how what who which that this these those
is are was were be been being have has had do does did doing will would could
should may might must can cannot couldn't wouldn't shouldn't won't don't didn't
i me my mine we us our ours you your yours he him his she her hers it its they
them their theirs for from to into onto in on at by with about over under of
as than then too very so just only also even still already ever never now here
there out up down off away back again also lots lot some any none all each every
both either neither few many much more most less least
it's i'm you're we're they're that's doesn't isn't won't can't
get gets got getting make makes made making take takes took taking give gives
gave giving go goes went going come comes came coming put puts putting
my your his her its our their good bad big small new old first last next
yeah yes no ok okay thanks thank please sure maybe really actually hmm
see seen seeing try tried trying need needs needed think thinks thought
know knows knew keep keeps kept let lets
same different other another somehow anywhere anyway anything something nothing
everything doing done says said said say saw seeing sure looking looked look looks
way ways thing things stuff bit little still want wants wanted trying
""".split())

tokens = re.findall(r"[a-z][a-z0-9_-]{2,}", prompt)
prompt_keywords = {t for t in tokens if t not in STOPWORDS and len(t) >= 4}

if not prompt_keywords:
    raise SystemExit

MATCH_THRESHOLD = 2
MAX_RESULTS = 4
WEIGHT_TITLE = 3
WEIGHT_SECTION_HEADING = 2

scores = []
for path in sorted(lessons_dir.glob("*.md")):
    try:
        text = path.read_text().lower()
    except Exception:
        continue

    title_match = re.search(r"^#\s+(.+)$", text, re.MULTILINE)
    title_text = title_match.group(1) if title_match else ""

    def section_text(name: str) -> str:
        m = re.search(rf"^##\s+{name}.*?(?=^## |\Z)", text, re.MULTILINE | re.DOTALL | re.IGNORECASE)
        return m.group(0) if m else ""
    symptom_text = section_text("Symptom")
    cause_text = section_text("Root cause")

    matched = set()
    score = 0
    for kw in prompt_keywords:
        if kw in text:
            matched.add(kw)
            score += 1
            if kw in title_text:
                score += WEIGHT_TITLE - 1
            if kw in symptom_text or kw in cause_text:
                score += WEIGHT_SECTION_HEADING - 1

    if len(matched) >= MATCH_THRESHOLD:
        scores.append((score, len(matched), path, matched, title_text.strip()))

if not scores:
    raise SystemExit

scores.sort(key=lambda x: (x[0], x[1], x[2].name), reverse=True)
top = scores[:MAX_RESULTS]

lines = [
    "[symptom-lesson-retriever] The user's message reads like a problem report. The following prior lessons match the symptom keywords — READ THEM BEFORE debugging from scratch. Apply their Prevention steps and check if the current symptom matches their Root cause. If a lesson clearly applies, state so explicitly and short-circuit to the fix.",
    "",
]
for score, matches, path, matched_kw, title in top:
    kw_str = ", ".join(sorted(matched_kw))
    lines.append(f"- {path}  [score={score}, matched={kw_str}]")
    if title:
        lines.append(f"  TITLE: {title}")
lines.append("")
lines.append("If none of these actually apply, continue your normal debugging — but be explicit about why they don't fit so the user can see your reasoning.")

context = "\n".join(lines)

print(json.dumps({
    "hookSpecificOutput": {
        "hookEventName": "UserPromptSubmit",
        "additionalContext": context,
    }
}))
PYEOF
