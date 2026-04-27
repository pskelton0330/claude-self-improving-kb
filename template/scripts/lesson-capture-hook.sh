#!/bin/bash
# Claude Code Stop hook — autonomous lesson capture.
#
# Fires at most ONCE per session, on the first stop after meaningful
# engineering work (Edit/Write/MultiEdit on a path under KB_PROJECTS_ROOT
# that is NOT under KB_VAULT). Subsequent stops in the same session exit
# silently. Multiple lessons in one session can still be captured manually
# (ask Claude to file a lesson about X).
#
# Autonomous policy: when the hook fires, Claude files the lesson directly.
# No y/n gates. The KB is git-tracked — bad entries are one revert away;
# missed lessons are lost forever. Bias toward capture.
#
# Revert: remove the Stop hook entry for this script from ~/.claude/settings.json.

set -e

# shellcheck disable=SC1091
source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/_lib.sh"

input=$(cat)

parse() {
  echo "$input" | env python3 -c "import json,sys; print(json.load(sys.stdin).get('$1',''))" 2>/dev/null || echo ""
}

cwd=$(parse cwd)
active=$(parse stop_hook_active)
session_id=$(parse session_id)
transcript_path=$(parse transcript_path)

kb_in_scope "$cwd" || exit 0
[[ "$active" == "True" ]] && exit 0
[ -z "$session_id" ] && exit 0
[ ! -f "$transcript_path" ] && exit 0

marker="/tmp/kb-lesson-hook-${session_id}.pos"
fire_marker="/tmp/kb-lesson-hook-${session_id}.fired"

# Once per session. If we've already fired once, stay silent.
if [ -f "$fire_marker" ]; then
  exit 0
fi

last_pos=$(cat "$marker" 2>/dev/null || echo 0)
current_size=$(stat -f %z "$transcript_path" 2>/dev/null || echo 0)

export KB_PROJECTS_ROOT KB_VAULT TRANSCRIPT_PATH="$transcript_path" LAST_POS="$last_pos"
has_work=$(env python3 <<'PYEOF'
import json
import os

projects_root = os.environ["KB_PROJECTS_ROOT"]
vault = os.environ["KB_VAULT"]
transcript = os.environ["TRANSCRIPT_PATH"]
last_pos = int(os.environ["LAST_POS"])

try:
    with open(transcript) as f:
        f.seek(last_pos)
        for line in f:
            try:
                entry = json.loads(line)
            except Exception:
                continue
            content = entry.get("message", {}).get("content", [])
            if not isinstance(content, list):
                continue
            for block in content:
                if block.get("type") != "tool_use":
                    continue
                if block.get("name", "") not in ("Edit", "Write", "MultiEdit"):
                    continue
                target = block.get("input", {}).get("file_path", "") or ""
                if not target.startswith(projects_root):
                    continue
                if target.startswith(vault):
                    continue
                print("yes")
                raise SystemExit
except Exception:
    pass
print("no")
PYEOF
)

echo "$current_size" > "$marker"

[[ "$has_work" != "yes" ]] && exit 0

# About to fire — mark this session as reviewed so we don't fire again.
touch "$fire_marker"

# Emit the block decision with the autonomous-capture instructions.
# We use a templated heredoc so KB_VAULT gets substituted.
cat <<EOF
{"decision": "block", "reason": "Lesson-capture hook (autonomous). You edited a project file under ${KB_PROJECTS_ROOT} this turn — assess and act without asking.\n\nCriteria (any one is enough):\n- Non-trivial bug fix (>~15 min diagnosis, or involved surprising error messages)\n- Surprising config gotcha, hardware quirk, or undocumented API behavior\n- Architectural decision with non-obvious rationale\n- Something future-you would thank past-you for writing down\n\nIF the work meets ANY criterion: FILE IT NOW. No approval prompt.\n  1. Write ${KB_VAULT}/wiki/lessons/YYYY-MM-DD-<kebab-title>.md using the schema at ${KB_VAULT}/CLAUDE.md. Frontmatter: type=lesson, date, severity (critical/high/medium/low), systems list (wikilinks to affected systems), promoted_to_hot (see below). Body: Symptom / Root cause / Fix / Prevention / References.\n  2. PROMOTE TO hot.md ONLY IF TRULY UNIVERSAL — the test is: 'would this bite me in a session on ANY project regardless of which one?' If yes (credentials, a network constraint that spans the fleet, a build/CI/dev-env rule, a tooling gotcha, a hardware pattern that affects multiple systems sharing that component) → one-line summary in ${KB_VAULT}/hot.md and promoted_to_hot: true. If it's specific to one system → promoted_to_hot: false; do NOT touch hot.md. System-specific lessons are surfaced automatically by the SessionStart hook when the user opens a session for that system. Being strict here keeps hot.md lean for long-term usefulness.\n  3. Append a one-line entry to ${KB_VAULT}/wiki/index.md under the Lessons section (pick the right dated subsection) so the lesson is discoverable. Format: '- [[YYYY-MM-DD-kebab-title]] — <one-line summary>'.\n  4. RUNBOOK PROMOTION (autonomous judgment). Look at the lesson's Prevention section. Does it describe a REPEATABLE STEP that belongs in a standard operating procedure — a command, config change, or check that applies whenever you do <X>? If YES: scan ${KB_VAULT}/wiki/runbooks/ for a matching one. If a relevant runbook exists, edit it to add the new step or warning at the right location, with a trailing '_Added from [[<lesson-slug>]] YYYY-MM-DD_' marker. If NO relevant runbook exists but the Prevention is substantial (5+ concrete steps describing a procedure), CREATE a new wiki/runbooks/<kebab-name>.md. If the Prevention is a CODE CONVENTION rather than a procedure — skip.\n  5. Append a line to ${KB_VAULT}/wiki/log.md: '## [YYYY-MM-DD] lesson | <title> (severity, systems, → hot.md if promoted, → <runbook> if graduated)'\n  6. Commit + push: 'git -C ${KB_VAULT} add -A && git -C ${KB_VAULT} commit -m \"lesson: <title>\" && git -C ${KB_VAULT} push' (push only if a remote is configured)\n  7. Tell the user in ONE SHORT SENTENCE what was captured.\n\nIF the work does NOT meet any criterion: respond with 'no lesson' in one short sentence and stop.\n\nJudgment rules:\n- Bias toward capture. Lessons are cheap to revert; misses are permanent.\n- Don't duplicate existing lessons. Quick check: 'ls ${KB_VAULT}/wiki/lessons/' and 'rg -l keyword ${KB_VAULT}/wiki/lessons/'. If already captured, skip.\n- Only ask the user for input if you're GENUINELY stuck on the title/scope — not as a default.\n- Never touch files outside ${KB_VAULT}/ during lesson capture."}
EOF
