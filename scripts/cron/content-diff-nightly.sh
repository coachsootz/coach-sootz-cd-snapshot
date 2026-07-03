#!/usr/bin/env bash
set -uo pipefail
LOG="/tmp/content-diff-$(date +%F).log"
bash /Users/openclaw/coach-sootz/scripts/content-diff.sh > "${LOG}" 2>&1
rc=$?
cat "${LOG}"
exit "${rc}"
