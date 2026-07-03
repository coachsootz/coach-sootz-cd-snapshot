#!/bin/bash
set -euo pipefail

FETCH_SCRIPT="/Users/openclaw/coach-sootz/research-inbox/scripts/fetch-avatar-questions.sh"
RAW_DIR="/Users/openclaw/coach-sootz/research-inbox/raw"
CREATOR_RAW_DIR="${RAW_DIR}/creator-reference"
LATEST_FILE="${RAW_DIR}/latest.ndjson"
CREATOR_LATEST_FILE="${RAW_DIR}/creator-reference-latest.ndjson"
RUN_STAMP="$(/bin/date +%Y-%m-%d-%H%M%S)"
OUT_FILE="${RAW_DIR}/raw-${RUN_STAMP}.ndjson"
CREATOR_OUT_FILE="${CREATOR_RAW_DIR}/raw-${RUN_STAMP}.ndjson"

export PATH="/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"
export OUT_FILE
export CREATOR_OUT_FILE
export FETCH_REDDIT="${FETCH_REDDIT:-0}"
export CURL_MAX_TIME="${CURL_MAX_TIME:-20}"
export X_SLEEP_SECONDS="${X_SLEEP_SECONDS:-1}"

for bin in /bin/bash /bin/date /bin/cp /bin/mkdir /usr/bin/wc /usr/bin/sed /opt/homebrew/bin/jq /usr/bin/curl /usr/bin/mktemp /usr/bin/base64; do
  if [[ ! -x "$bin" ]]; then
    echo "AVATAR_FETCH_ERROR missing_binary=$bin" >&2
    exit 127
  fi
done

if [[ ! -x "$FETCH_SCRIPT" && ! -f "$FETCH_SCRIPT" ]]; then
  echo "AVATAR_FETCH_ERROR missing_script=$FETCH_SCRIPT" >&2
  exit 127
fi

/bin/mkdir -p "$RAW_DIR" "$CREATOR_RAW_DIR"

script_output="$(/bin/bash "$FETCH_SCRIPT")"

if [[ ! -f "$OUT_FILE" ]]; then
  echo "AVATAR_FETCH_ERROR missing_output=$OUT_FILE" >&2
  exit 1
fi
if [[ ! -f "$CREATOR_OUT_FILE" ]]; then
  echo "AVATAR_FETCH_ERROR missing_creator_output=$CREATOR_OUT_FILE" >&2
  exit 1
fi

item_count="$(/opt/homebrew/bin/jq -s 'length' "$OUT_FILE")"
if [[ "$item_count" -le 0 ]]; then
  echo "AVATAR_FETCH_ERROR zero_items out_file=$OUT_FILE" >&2
  exit 2
fi
creator_item_count="$(/opt/homebrew/bin/jq -s 'length' "$CREATOR_OUT_FILE")"
if [[ "$creator_item_count" -le 0 ]]; then
  echo "AVATAR_FETCH_ERROR zero_creator_items out_file=$CREATOR_OUT_FILE" >&2
  exit 2
fi

avatar_bad_count="$(/opt/homebrew/bin/jq -s '[.[] | select(.source_type != "avatar-question")] | length' "$OUT_FILE")"
creator_bad_count="$(/opt/homebrew/bin/jq -s '[.[] | select(.source_type != "creator-reference")] | length' "$CREATOR_OUT_FILE")"
if [[ "$avatar_bad_count" -ne 0 ]]; then
  echo "AVATAR_FETCH_ERROR avatar_source_type_mismatch count=$avatar_bad_count" >&2
  exit 3
fi
if [[ "$creator_bad_count" -ne 0 ]]; then
  echo "AVATAR_FETCH_ERROR creator_source_type_mismatch count=$creator_bad_count" >&2
  exit 3
fi

/bin/cp "$OUT_FILE" "$LATEST_FILE"
/bin/cp "$CREATOR_OUT_FILE" "$CREATOR_LATEST_FILE"

latest_bytes="$(/usr/bin/wc -c < "$LATEST_FILE" | /usr/bin/sed 's/[^0-9]//g')"
creator_latest_bytes="$(/usr/bin/wc -c < "$CREATOR_LATEST_FILE" | /usr/bin/sed 's/[^0-9]//g')"

echo "AVATAR_FETCH_OK"
echo "OUT_FILE=$OUT_FILE"
echo "ITEM_COUNT=$item_count"
echo "LATEST_FILE=$LATEST_FILE"
echo "LATEST_BYTES=$latest_bytes"
echo "CREATOR_OUT_FILE=$CREATOR_OUT_FILE"
echo "CREATOR_ITEM_COUNT=$creator_item_count"
echo "CREATOR_LATEST_FILE=$CREATOR_LATEST_FILE"
echo "CREATOR_LATEST_BYTES=$creator_latest_bytes"
