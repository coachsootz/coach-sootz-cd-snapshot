#!/usr/bin/env bash
# transcribe-ingest-2026-04-26.sh
# Wrapper: transcribe 7 remaining untranscribed videos, embed to LanceDB, then qmd update BM25 index.
# CPU int8 / CTranslate2 mainline (MPS not supported — see .learnings/faster-whisper-mps.md)
# Background job — do not run interactively.

LOG=~/.openclaw/workspace/logs/batch-transcribe-2026-04-26.log
BATCH=~/.openclaw/workspace/scripts/batch-transcribe-ingest.sh
KB=~/coach-sootz/knowledge-vault

mkdir -p ~/.openclaw/workspace/logs

log() { echo "[$(date '+%H:%M:%S')] $*" | tee -a "$LOG"; }

log "=== 2026-04-26 transcription run started (7 videos) ==="
log "PID: $$"

# Run batch transcribe + lancedb embed
bash "$BATCH" >> "$LOG" 2>&1
BATCH_EXIT=$?

log "=== Batch done (exit $BATCH_EXIT). Running qmd update... ==="

# Update BM25 index with new transcripts
cd "$KB" && qmd update >> "$LOG" 2>&1
QMD_EXIT=$?

log "=== qmd update done (exit $QMD_EXIT) ==="
log "=== All done. Check $LOG for details. ==="
