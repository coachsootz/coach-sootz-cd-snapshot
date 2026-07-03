#!/usr/bin/env bash
set -euo pipefail

CORY_ID="38cc6c24-9749-4e18-ad93-d166b95544b3"
VIGOROUS_ID="84a6a1a2-cf19-4776-97ed-6c0908a3c96f"
SELF_ID="${YOUTUBE_REENABLE_CRON_ID:-}"

openclaw cron enable "$CORY_ID" --expect-final --timeout 30000 >/dev/null
openclaw cron enable "$VIGOROUS_ID" --expect-final --timeout 30000 >/dev/null

if [[ -n "$SELF_ID" ]]; then
  openclaw cron disable "$SELF_ID" --expect-final --timeout 30000 >/dev/null
fi

printf 'youtube-monitors-friday-reenable: enabled Cory_Fit=%s VigorousSteve=%s self_disabled=%s\n' "$CORY_ID" "$VIGOROUS_ID" "${SELF_ID:-NO_SELF_ID}"
