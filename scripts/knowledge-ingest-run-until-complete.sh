#!/usr/bin/env bash
set -uo pipefail

BASE="/Users/openclaw/.openclaw/workspace/ingest-queues/auto"
RUNS="${BASE}/runs"
LOG="${BASE}/run-until-complete.log"
PIDFILE="${BASE}/run-until-complete.pid"
WRAPPER="/Users/openclaw/.openclaw/workspace/scripts/auto-knowledge-ingest-launchd-wrapper.sh"
STATE="${BASE}/ingested-state.jsonl"
ROOT="/Users/openclaw/coach-sootz"
mkdir -p "${BASE}" "${RUNS}"
touch "${LOG}"
chmod 600 "${LOG}" 2>/dev/null || true
printf '%s\n' "$$" > "${PIDFILE}"
trap 'rm -f "${PIDFILE}"; log "STOP signal_or_exit"' EXIT INT TERM

log(){ printf '%s\t%s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "${LOG}"; }

active_ingest_pids(){ pgrep -f 'auto-knowledge-ingest|transcribe-one.py|lancedb-ingest.mjs' 2>/dev/null | grep -v "^$$$" || true; }

remaining_count(){
  python3 - <<'PY'
import json, os
from pathlib import Path
root=Path('/Users/openclaw/coach-sootz')
state=Path('/Users/openclaw/.openclaw/workspace/ingest-queues/auto/ingested-state.jsonl')
allowed={'.md','.txt','.pdf','.docx','.xlsx','.csv','.mp4','.mov','.mkv','.m4a','.mp3','.wav','.png','.jpg','.jpeg','.webp'}

def skip(p: Path):
    name=p.name
    s=str(p)
    if name.startswith('.') or name.endswith(('.log','.lock','.tmp','.bak')) or '.bak.' in name:
        return True
    if any(part in s for part in ['/node_modules/','/.git/','/.obsidian/cache/','/system-docs/openclaw/','/Library/','/Caches/']):
        return True
    if p.suffix.lower()=='.json':
        return True
    if p.suffix.lower() not in allowed:
        return True
    if p.suffix.lower() in {'.png','.jpg','.jpeg','.webp'}:
        lower=s.lower()
        if not any(x in lower for x in ['bloodwork','intake','brand+offer','brand-offer','brand + offer','frameworks','/m.a.r.c.h/']):
            return True
    return False
ok=set()
if state.exists():
    for line in state.read_text(errors='ignore').splitlines():
        try: r=json.loads(line)
        except Exception: continue
        if r.get('status')=='OK':
            ok.add(r.get('path'))
rem=0
for p in root.rglob('*'):
    if not p.is_file(): continue
    sp=str(p)
    if skip(p): continue
    if sp not in ok:
        rem+=1
print(rem)
PY
}

iteration=0
while true; do
  iteration=$((iteration+1))
  rem="$(remaining_count 2>/dev/null || echo unknown)"
  log "CHECK iteration=${iteration} remaining=${rem}"
  if [ "${rem}" = "0" ]; then
    log "COMPLETE no_remaining_supported_files"
    exit 0
  fi

  pids="$(active_ingest_pids)"
  if [ -n "${pids}" ]; then
    log "WAIT active_pids=$(printf '%s' "${pids}" | tr '\n' ',' | sed 's/,$//')"
    sleep 300
    continue
  fi

  # Prefer explicit backlog until exhausted, then recent/full tree pass.
  run_id="run-until-complete-${iteration}-$(date '+%Y%m%d-%H%M%S')"
  log "START run_id=${run_id} remaining_before=${rem}"
  RUN_ID="${run_id}" RESUME_BACKLOG=0 FULL_TREE=1 MAX_RUNTIME_SEC=2700 MAX_TRANSCRIBE_SEC=900 SPEND_CAP_USD=5 /bin/bash "${WRAPPER}"
  rc=$?
  log "DONE run_id=${run_id} rc=${rc}"
  if [ "${rc}" -ne 0 ]; then
    log "STOP wrapper_failed rc=${rc}"
    exit "${rc}"
  fi
  sleep 10
done
