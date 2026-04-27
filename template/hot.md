# hot.md — always-loaded gotchas

Curated short list of universal gotchas. If it's here, Claude treats it as ground truth for every session.
Full detail lives in `wiki/lessons/` and `wiki/components/`.

**Keep this file under 2KB.** If it grows past that, demote the narrowest entries back to `wiki/lessons/`.

---

## How to use this file

- Promote a lesson here ONLY if it would bite you in a session on **any** project regardless of which one — credentials, network constraints that span the fleet, build/CI/dev-env rules, tooling gotchas, hardware patterns shared across multiple systems.
- Do NOT promote system-specific lessons. Those surface automatically via the SessionStart hook when the user opens a session for that system.
- Format: one line per entry, grouped by category. Wikilink to the full lesson.

---

## Example categories (delete and replace with your own)

### Credentials & hosts
- _no entries yet — promote your first universal credential reminder here_

### Networking hard constraints
- _no entries yet_

### Build / dev gotchas
- _no entries yet_

### Hardware gotchas
- _no entries yet_

### Deployment
- _no entries yet_

### Safety
- _no entries yet_

---
*Promote entries here only when universal (cross-system). Per-system detail belongs in `wiki/systems/<name>.md` or `wiki/lessons/`.*
