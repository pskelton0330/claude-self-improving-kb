# _lib.sh — shared by all hook scripts. Sourced, not executed.
#
# Sets:
#   KB_VAULT              — absolute path to the vault root (this script's grandparent)
#   KB_PROJECTS_ROOT      — absolute path under which project sessions trigger hooks
#                           (loaded from <vault>/.kb-config.sh, falls back to env, then $HOME)
#
# Usage at top of every hook script:
#   source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/_lib.sh"

# Resolve vault from this script's location: scripts/_lib.sh → vault is one level up.
KB_VAULT="$(dirname "$(dirname "$(realpath "${BASH_SOURCE[0]}")")")"

# Load user config if present. .kb-config.sh sets KB_PROJECTS_ROOT.
if [ -f "$KB_VAULT/.kb-config.sh" ]; then
  # shellcheck disable=SC1090,SC1091
  source "$KB_VAULT/.kb-config.sh"
fi

# Fallbacks if config didn't set it.
KB_PROJECTS_ROOT="${KB_PROJECTS_ROOT:-$HOME}"

# Convenience: scope check used by every hook.
# Returns 0 (true) if cwd is under KB_PROJECTS_ROOT and NOT under KB_VAULT.
kb_in_scope() {
  local cwd="$1"
  [[ "$cwd" == "$KB_PROJECTS_ROOT"* ]] || return 1
  [[ "$cwd" == "$KB_VAULT"* ]] && return 1
  return 0
}

export KB_VAULT KB_PROJECTS_ROOT
