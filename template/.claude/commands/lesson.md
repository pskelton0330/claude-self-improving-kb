---
description: Capture a lesson autonomously from the current session's fix
---

# /lesson — capture autonomously

You just helped resolve a bug, incident, or unusual decision. File the lesson directly.
No approval prompt. Bias toward capture — the KB is cheap to revert, missed lessons are gone.

## Steps

1. **Assess.** Does this pass any of:
   - Non-trivial bug fix (>~15 min diagnosis, or surprising error messages)
   - Config gotcha, hardware quirk, or undocumented API behavior
   - Architectural decision with non-obvious rationale
   - Something future-you would thank past-you for writing down

   If none apply: respond `no lesson worth capturing` in one line and stop.

2. **Check for duplicates.** `rg -l '<keyword>' <KB_VAULT>/wiki/lessons/`. If the lesson already exists, respond `already in the wiki as <slug>` and stop.

3. **Write the lesson.** Path: `<KB_VAULT>/wiki/lessons/YYYY-MM-DD-<kebab-title>.md`

   Frontmatter:
   ```yaml
   ---
   type: lesson
   date: YYYY-MM-DD
   severity: critical | high | medium | low
   systems: [<wikilinks to affected systems>]
   promoted_to_hot: true | false
   ---
   ```

   Body sections (all required):
   - `## Symptom` — one or two sentences
   - `## Root cause` — the underlying truth
   - `## Fix` — exact commands, paths, config changes
   - `## Prevention` — how to catch/avoid next time
   - `## References` — `[[wikilinks]]` to related systems, and any commits/MRs

4. **Promote to `hot.md` ONLY if truly universal.** The test: *"Would this bite me in a session on **any** project regardless of which one?"*
   - Promote only if YES — credentials, a fleet-wide network constraint, a build/CI/dev-env rule, a tooling gotcha, a hardware pattern shared across multiple systems. Set `promoted_to_hot: true` and add a one-line entry to `<KB_VAULT>/hot.md` under the right section.
   - Do NOT promote if it's specific to one system. Set `promoted_to_hot: false` and leave hot.md alone. System-specific lessons surface automatically via the SessionStart hook when the user opens a session for that system.
   - Bias: when uncertain, **don't promote**. hot.md bloat is the failure mode.

5. **Add to index.** Append one line to `<KB_VAULT>/wiki/index.md` under the Lessons section (pick the correct dated subsection). Format:
   ```
   - `[[YYYY-MM-DD-kebab-title]]` — <one-line summary>
   ```

6. **Append to log.** Add a line to `<KB_VAULT>/wiki/log.md`:
   ```
   ## [YYYY-MM-DD] lesson | <title> (severity, systems, → hot.md if promoted)
   ```

7. **Commit + push.**
   ```
   git -C <KB_VAULT> add -A
   git -C <KB_VAULT> commit -m "lesson: <title>"
   git -C <KB_VAULT> push
   ```

8. **Report.** One short sentence to the user. Example: *"Filed lesson: `<title>` (high severity, system-x + system-y, promoted to hot.md)."*

## Rules

- **Autonomous.** No y/n prompts. Exercise judgment. File the lesson or don't — don't ask.
- **Keep lessons short.** Long context belongs in the linked system page, not the lesson.
- **If the bug isn't yet understood**: do NOT fabricate symptom/cause/fix. Respond `bug not yet fully understood; file lesson after root cause confirmed` and stop.
- **Never touch files outside `<KB_VAULT>/`** during lesson capture.
- **Only defer to the user** if the title or scope is genuinely ambiguous (not as a default).
