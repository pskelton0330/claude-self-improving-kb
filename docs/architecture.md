# Architecture

## The problem

LLM coding assistants forget. Every new session starts from zero — same bugs get re-diagnosed, same gotchas re-discovered, same "oh right, you have to set X" moments happen weekly. Standard fixes (cramming everything into `CLAUDE.md`, longer system prompts) hit context limits fast and don't scale across many projects.

## The shape of the solution

Externalize the assistant's long-term memory into a plain-text vault you own. Make Claude:

1. **Read** the right pages at the right time (auto-primed via SessionStart hook).
2. **Write** lessons after non-trivial work, autonomously, with strict schema (Stop hook + `/lesson` command).
3. **Recall** prior lessons when you report a symptom (UserPromptSubmit hook scores all lessons by keyword overlap, injects matches).
4. **Curate** the vault when it grows (`/wiki-lint`, `/digest`).

The vault is just markdown + a few hook scripts. No services to run. No plugins. It's git-tracked so you can revert anything.

## The three-layer model

| Layer | Path | Mutability | Purpose |
|---|---|---|---|
| **raw** | `raw/` | append-only by user, LLM **never** writes | Source of truth — whatever you drop in, untouched |
| **wiki** | `wiki/` | LLM-owned, structured | Distilled, wikilinked, schema-enforced |
| **hot** | `hot.md` | LLM-curated, <2KB | Always loaded into every project session |

The asymmetry matters: the LLM compiles `wiki/` from `raw/` and from session experience, but never modifies `raw/`. If a source is wrong, the LLM flags the contradiction in `wiki/` and leaves the raw file alone. This makes the system trustworthy — your inputs are immutable.

## Hook scopes

Hooks fire only for sessions opened **under `KB_PROJECTS_ROOT`** AND **outside the vault**. This avoids:
- Firing during the vault's own development (where you're editing wiki pages by hand)
- Firing for sessions outside your work (e.g. random scratch dirs in `/tmp`)

Scope is enforced by `kb_in_scope()` in `scripts/_lib.sh`, called at the top of every hook.

## Why autonomous capture

Manual lesson capture (suggesting `/lesson` after every fix) sounds polite but fails in practice — you forget, or the moment passes, or you're tired. The Stop hook removes the decision: after any turn that edited project files, Claude is forced to evaluate whether the work warrants a lesson, and file it if so. Once per session, so it doesn't get noisy.

Bias toward capture because lessons are cheap to revert (one git commit) and misses are permanent. The acknowledgment-triggered path bypasses the once-per-session cap because "it works" after a debug arc is the highest-signal moment for capture.

## Why symptom-triggered recall

The hardest re-debugging happens when the user describes a symptom that already has a lesson in the vault — but Claude doesn't know to look. The symptom retriever scans every `wiki/lessons/*.md` on every problem-shaped prompt, scores by keyword overlap (with weighting for hits in the title and Symptom/Root cause sections), and surfaces the top 4 matches as context. If a match clearly applies, Claude is instructed to short-circuit to the Fix instead of re-deriving it.

Threshold (2+ unique keyword matches) keeps it from firing on weak matches. The list of paths goes into context cheap; reading the actual files only happens if Claude judges them relevant.

## Why a config file instead of env vars

Hooks fire in subshells launched by Claude Code with limited environment inheritance. Sourcing `<vault>/.kb-config.sh` makes the config follow the vault around — clone the vault to a different machine, edit one file, hooks work again. No global env to set up.

## What this isn't

- Not a knowledge management system for general note-taking — it's narrowly scoped to LLM-coding-assistant memory.
- Not a vector store. Keyword matching on small (<10 KB) lesson files is fast and explainable. Semantic search is explicitly NOT used because the failure mode (matching on adjacent topics) is worse than missing matches.
- Not a research wiki. If you want to dump papers and articles, use `/digest` — but compile them, don't accumulate raw files indefinitely.
