#!/usr/bin/env bash
# batch-transcribe-ingest.sh
# Transcribes all .mp4 files without a matching .md using faster-whisper (CPU int8),
# then embeds each transcript into LanceDB via lancedb-ingest.mjs.
# Concurrency: 1 file at a time (no parallelism).
#
# Usage: bash batch-transcribe-ingest.sh [--dry-run]
# Log: ~/.openclaw/workspace/logs/batch-transcribe-2026-04-25.log

BASE=~/coach-sootz/knowledge-vault/courses/"Elite Coaching Academy Mentorship"
INGEST_SCRIPT=~/.openclaw/workspace/scripts/lancedb-ingest.mjs
LOG_DIR=~/.openclaw/workspace/logs
LOG="$LOG_DIR/batch-transcribe-2026-04-25.log"
TRANSCRIBE_PY=~/.openclaw/workspace/scripts/transcribe-one.py
DRY_RUN="${1:-}"

mkdir -p "$LOG_DIR"

log() { echo "[$(date '+%H:%M:%S')] $*" | tee -a "$LOG"; }

log "=== Batch transcribe+ingest started (CPU int8, concurrency=1) ==="
log "Base: $BASE"

TOTAL=0
TRANSCRIBED=0
EMBEDDED=0
FAILED=0

while IFS= read -r mp4; do
  dir=$(dirname "$mp4")
  base=$(basename "$mp4" .mp4)
  md="$dir/$base.md"

  if [ -f "$md" ]; then
    log "SKIP (exists): $base"
    continue
  fi

  ((TOTAL++))
  log "--- [$TOTAL] $base ---"

  if [ "$DRY_RUN" = "--dry-run" ]; then
    log "DRY RUN: would transcribe + embed: $base"
    continue
  fi

  # Transcribe via Python script
  log "Transcribing: $base"
  if python3 "$TRANSCRIBE_PY" "$mp4" "$md" >> "$LOG" 2>&1; then
    ((TRANSCRIBED++))
    BYTES=$(wc -c < "$md" | tr -d ' ')
    log "✅ Transcript saved: $base.md ($BYTES bytes)"
  else
    ((FAILED++))
    log "❌ FAILED transcription: $base"
    continue
  fi

  # Embed to LanceDB
  log "Embedding: $base.md"
  if node "$INGEST_SCRIPT" "$md" >> "$LOG" 2>&1; then
    ((EMBEDDED++))
    log "✅ Embedded: $base.md"
  else
    ((FAILED++))
    log "❌ FAILED embed: $base.md"
  fi

done < <(find "$BASE" -name "*.mp4" | sort)

# qmd update runs ONCE at the end — never inside the loop.
# Running qmd update per-file causes SQLITE_BUSY_RECOVERY when agents are active.
# See .learnings/CONCURRENCY.md C001.
log "=== Running qmd update (single pass, end-only) ==="
cd ~/coach-sootz/knowledge-vault && qmd update >> "$LOG" 2>&1
QMD_EXIT=$?
log "=== qmd update done (exit $QMD_EXIT) ==="

log "=== DONE === Transcribed: $TRANSCRIBED | Embedded: $EMBEDDED | Failed: $FAILED | Total queued: $TOTAL"
