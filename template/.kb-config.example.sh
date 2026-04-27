# .kb-config.sh — sourced by every hook script.
#
# Copy this file to .kb-config.sh and fill in your paths.
# .kb-config.sh is gitignored so each user's paths stay local.

# Absolute path to this vault (the directory containing CLAUDE.md, hot.md, wiki/, etc).
# Default: derived from the hook script's own location, no need to set unless you're doing something custom.
# KB_VAULT="$HOME/my-kb"

# Absolute path to the root of your project work — the parent folder under which
# the hooks fire. Sessions opened anywhere under this path get the prime+capture treatment.
# Sessions opened inside KB_VAULT itself are excluded automatically.
#
# Example: if you keep all your work under ~/code/, set KB_PROJECTS_ROOT="$HOME/code"
KB_PROJECTS_ROOT="$HOME/projects"
