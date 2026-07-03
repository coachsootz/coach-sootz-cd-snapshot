#!/usr/bin/env bash
set -uo pipefail
BASE="/Users/openclaw/.openclaw/workspace/ingest-queues/auto"
SCRIPT="/Users/openclaw/.openclaw/workspace/scripts/knowledge-ingest-run-until-complete.sh"
LOG="${BASE}/run-until-complete.watchdog.log"
PIDFILE="${BASE}/run-until-complete.pid"
mkdir -p "${BASE}"
touch "${LOG}"
chmod 600 "${LOG}" 2>/dev/null || true
log(){ printf '%s\t%s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "${LOG}"; }
active_controller(){
  if [ -s "${PIDFILE}" ]; then
    pid="$(cat "${PIDFILE}" 2>/dev/null || true)"
    if [ -n "${pid}" ] && kill -0 "${pid}" 2>/dev/null; then
      ps -p "${pid}" -o command= 2>/dev/null | grep -q 'knowledge-ingest-run-until-complete' && return 0
    fi
  fi
  pgrep -f 'knowledge-ingest-run-until-complete.sh' >/dev/null 2>&1
}
if active_controller; then
  log "OK controller_active"
  exit 0
fi
if pgrep -f 'auto-knowledge-ingest|transcribe-one.py|lancedb-ingest.mjs' >/dev/null 2>&1; then
  log "OK worker_active_no_controller"
  exit 0
fi
run_id="watchdog-$(date '+%Y%m%d-%H%M%S')"
out="${BASE}/run-until-complete.${run_id}.out"
log "RESTART ${run_id}"
nohup /bin/bash "${SCRIPT}" > "${out}" 2>&1 &
log "RESTARTED pid=$! out=${out}"
