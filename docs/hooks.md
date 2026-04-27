# Hooks reference

All four hook scripts live in `<vault>/scripts/` and source `_lib.sh` for vault/projects-root discovery.

## `_lib.sh` — shared library

Sourced by every hook. Sets:
- `KB_VAULT` — derived from the script's own location (parent of `scripts/`)
- `KB_PROJECTS_ROOT` — loaded from `<vault>/.kb-config.sh`, falls back to `$HOME`

Defines `kb_in_scope <cwd>` — returns true if `cwd` is under `KB_PROJECTS_ROOT` and NOT under `KB_VAULT`. Used at the top of every hook to scope-gate.

## `session-start-hook.sh` — SessionStart

**Fires:** once when a new Claude Code session opens.

**Behavior:**
1. Walk up from `cwd` toward `KB_PROJECTS_ROOT`, looking for a directory whose lowercase-kebab name matches a file in `wiki/systems/`.
2. If found, inline the full system page as `additionalContext`.
3. Pull every dated-slug wikilink from the page (`[[YYYY-MM-DD-...]]`) and append a list of those lesson paths so Claude knows what to read if needed.

**Silent failures:** no system page match → exit silently. Out of scope → exit silently. This is the right behavior — most projects don't have a system page.

## `lesson-capture-hook.sh` — Stop

**Fires:** at the end of any turn.

**Behavior:**
1. Scope-gate (skip vault, skip non-projects).
2. Skip if `stop_hook_active=True` (we're being called from inside a hook-induced stop — avoid recursion).
3. Skip if this session has already fired the lesson hook once (`/tmp/kb-lesson-hook-<session>.fired` marker).
4. Scan the transcript for `Edit`/`Write`/`MultiEdit` tool calls on files under `KB_PROJECTS_ROOT` (excluding the vault). If none, exit silently.
5. If meaningful work happened, emit `{"decision": "block", "reason": "..."}` with the autonomous-capture instructions. Claude can't return its planned response — it has to evaluate the lesson criterion first.

**Once-per-session cap** is intentional. Multiple lessons in one session can still be captured manually ("file a lesson about X"). The cap prevents the hook from re-firing every turn.

## `debug-ack-sniffer.sh` — UserPromptSubmit

**Fires:** every user prompt in scope.

**Behavior:**
1. Check the prompt for positive-fix-acknowledgment phrases (`it works`, `that worked`, `perfect`, etc.) — word-boundary matched.
2. Filter false positives: if a negation prefix (`not`, `still doesn't`, etc.) appears within 25 chars before the positive phrase, treat as negative.
3. If positive ack matched, scan the last 40 transcript entries for "debugging arc" evidence: 2+ edits to the same file, OR explicit friction phrases from the user.
4. Both signals present → emit `additionalContext` nudging Claude to consider lesson capture before responding.

**Non-blocking.** Just adds context. The behavior rule in `CLAUDE.md` tells Claude what to do with it.

## `symptom-lesson-retriever.sh` — UserPromptSubmit

**Fires:** every user prompt in scope.

**Behavior:**
1. Check the prompt for problem/symptom phrases (`doesn't work`, `broken`, `error`, `why is`, etc.).
2. Tokenize the prompt; drop stopwords; keep words ≥4 chars.
3. For every `wiki/lessons/*.md`, score by:
   - +1 per unique keyword in the file
   - +3 per keyword in the H1 title
   - +2 per keyword in `## Symptom` or `## Root cause` sections
4. Threshold: 2+ unique keyword matches.
5. Top 4 results → emit paths + matched terms + titles as `additionalContext`.

**Non-blocking.** Tells Claude to read the matches before debugging from scratch.

## How they compose

```
project session opens
  └── SessionStart hook → primes with system page (if any)

user prompts
  ├── UserPromptSubmit (ack-sniffer) → nudge if "it works"
  └── UserPromptSubmit (symptom-retriever) → matches if problem report

claude works, makes edits

user prompts again
  └── (same UserPromptSubmit hooks)

turn ends
  └── Stop hook → autonomous lesson capture if meaningful work happened
                  (once per session)
```

Hooks are independent — disabling one doesn't break the others.

## Settings.json wiring

The installer prints this. You merge it into `~/.claude/settings.json`:

```json
{
  "hooks": {
    "SessionStart": [
      { "matcher": "", "hooks": [
        { "type": "command", "command": "bash /path/to/vault/scripts/session-start-hook.sh" }
      ]}
    ],
    "Stop": [
      { "matcher": "", "hooks": [
        { "type": "command", "command": "bash /path/to/vault/scripts/lesson-capture-hook.sh" }
      ]}
    ],
    "UserPromptSubmit": [
      { "matcher": "", "hooks": [
        { "type": "command", "command": "bash /path/to/vault/scripts/debug-ack-sniffer.sh" },
        { "type": "command", "command": "bash /path/to/vault/scripts/symptom-lesson-retriever.sh" }
      ]}
    ]
  }
}
```

If you have existing hooks (e.g. notification sounds), add to the array — don't replace.
