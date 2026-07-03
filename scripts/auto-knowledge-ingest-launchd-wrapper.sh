#!/usr/bin/env bash
set -uo pipefail

BASE="/Users/openclaw/.openclaw/workspace/ingest-queues/auto"
RUNS="${BASE}/runs"
LOCK="${BASE}/auto-ingest.lock"
WRAPPER_LOG="${BASE}/launchd.log"
SCRIPT="/Users/openclaw/.openclaw/workspace/scripts/auto-knowledge-ingest.sh"
mkdir -p "${RUNS}" "${BASE}"
touch "${WRAPPER_LOG}"
chmod 600 "${WRAPPER_LOG}" 2>/dev/null || true

log(){ printf '%s\t%s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "${WRAPPER_LOG}"; }

if [ -e "${LOCK}" ]; then
  oldpid="$(cat "${LOCK}" 2>/dev/null || true)"
  if [ -n "${oldpid}" ] && kill -0 "${oldpid}" 2>/dev/null; then
    log "SKIP already_running pid=${oldpid}"
    exit 0
  fi
  log "STALE_LOCK removing pid=${oldpid:-unknown}"
  rm -f "${LOCK}"
fi

printf '%s\n' "$$" > "${LOCK}"
trap 'rm -f "${LOCK}"' EXIT INT TERM

RUN_ID="${RUN_ID:-launchd-$(date '+%Y%m%d-%H%M%S')}"
export RUN_ID
export RESUME_BACKLOG="${RESUME_BACKLOG:-0}"
export FULL_TREE="${FULL_TREE:-0}"
export MAX_RUNTIME_SEC="${MAX_RUNTIME_SEC:-14400}"
export MAX_TRANSCRIBE_SEC="${MAX_TRANSCRIBE_SEC:-1800}"
export SPEND_CAP_USD="${SPEND_CAP_USD:-5}"

log "START run_id=${RUN_ID} resume_backlog=${RESUME_BACKLOG} full_tree=${FULL_TREE} max_runtime=${MAX_RUNTIME_SEC} sample_limit=${SAMPLE_LIMIT:-0}"
/bin/bash "${SCRIPT}"
rc=$?
log "DONE run_id=${RUN_ID} rc=${rc}"
exit "${rc}"
