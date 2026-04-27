#!/bin/bash
# Weekly lesson audit runner.
#
# Invoked by a scheduler (LaunchAgent on macOS, cron on Linux). Also safe to
# run manually: bash <vault>/scripts/audit-lessons.sh
#
# Workflow:
#   1. Run the Python audit → writes wiki/audit-reports/YYYY-MM-DD.md,
#      deletes clear junk lessons, flags suspect ones.
#   2. If anything changed, append wiki/log.md, commit + push (if remote configured).
#   3. Exit 0 on success (including "no changes"), non-zero only on error.

set -e

# Scheduler context (LaunchAgent / cron) has minimal PATH — set explicitly.
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"

# shellcheck disable=SC1091
source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/_lib.sh"

cd "$KB_VAULT"

DATE=$(date +%Y-%m-%d)

# 1. Run audit
SUMMARY=$(env python3 "$KB_VAULT/scripts/audit-lessons.py")
DELETED_COUNT=$(echo "$SUMMARY" | env python3 -c "import json,sys; d=json.load(sys.stdin); print(len(d.get('deleted',[])))")
SUSPECT_COUNT=$(echo "$SUMMARY" | env python3 -c "import json,sys; d=json.load(sys.stdin); print(d.get('suspect_count',0))")
HOT_ISSUE_COUNT=$(echo "$SUMMARY" | env python3 -c "import json,sys; d=json.load(sys.stdin); print(len(d.get('hot_issues',[])))")

# Push only if a remote is configured; skip silently otherwise.
push_if_remote() {
  if git remote get-url origin >/dev/null 2>&1; then
    git push -q
  fi
}

# 2. If nothing changed, exit quietly (still commit the "all clean" report for trail)
if [ "$DELETED_COUNT" = "0" ] && [ "$SUSPECT_COUNT" = "0" ] && [ "$HOT_ISSUE_COUNT" = "0" ]; then
  if ! git diff --quiet "wiki/audit-reports/$DATE.md" 2>/dev/null; then
    git add "wiki/audit-reports/$DATE.md"
    git commit -q -m "audit: $DATE — all clean"
    push_if_remote
  fi
  exit 0
fi

# 3. Append log.md entry
LOG_LINE="## [$DATE] audit | Deleted $DELETED_COUNT junk lessons, flagged $SUSPECT_COUNT suspect, $HOT_ISSUE_COUNT hot.md issues — see wiki/audit-reports/$DATE.md"
echo "$LOG_LINE" >> wiki/log.md

# 4. Commit + push
git add -A
git commit -q -m "audit: $DATE — $DELETED_COUNT deleted, $SUSPECT_COUNT suspect, $HOT_ISSUE_COUNT hot issues"
push_if_remote

echo "Audit complete: deleted=$DELETED_COUNT, suspect=$SUSPECT_COUNT, hot_issues=$HOT_ISSUE_COUNT"
exit 0
