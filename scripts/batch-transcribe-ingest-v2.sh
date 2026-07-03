#!/usr/bin/env bash
# batch-transcribe-ingest-v2.sh
# Full-vault transcription + PDF extraction + LanceDB embedding.
# Scans ALL of knowledge-vault, not just ECA.
#
# Usage: bash batch-transcribe-ingest-v2.sh [--dry-run]
# Log: ~/.openclaw/workspace/logs/batch-transcribe-YYYY-MM-DD.log
#
# Rules:
# - Concurrency: 1 file at a time (no parallelism) — C001 rule
# - qmd update runs ONCE at the very end — never per-file
# - Never run qmd embed — permanently blocked (crashes on files >80KB)
# - WAP→Whop, "body Tim's"→"body temps" corrections applied post-transcription

export PATH="$PATH:/Users/openclaw/.cargo/bin:/opt/homebrew/bin"

VAULT=~/coach-sootz/knowledge-vault
INGEST_SCRIPT=~/.openclaw/workspace/scripts/lancedb-ingest.mjs
LOG_DIR=~/.openclaw/workspace/logs
DATE=$(date '+%Y-%m-%d')
LOG="$LOG_DIR/batch-transcribe-${DATE}.log"
TRANSCRIBE_PY=~/.openclaw/workspace/scripts/transcribe-one.py
DRY_RUN="${1:-}"

mkdir -p "$LOG_DIR"

log() { echo "[$(date '+%H:%M:%S')] $*" | tee -a "$LOG"; }

log "=== batch-transcribe-ingest-v2 started ==="
log "Vault: $VAULT"
log "Dry run: ${DRY_RUN:-no}"

TOTAL_VIDEO=0
TRANSCRIBED=0
TOTAL_PDF=0
PDF_EXTRACTED=0
TOTAL_EXTRA=0
EXTRA_EXTRACTED=0
TOTAL_MP3=0
TRANSCRIBED_MP3=0
EMBEDDED=0
FAILED=0
START_TIME=$(date +%s)

# ─────────────────────────────────────────────
# PHASE 1: VIDEO TRANSCRIPTION
# Scan all .mp4 in vault that have no matching .md
# ─────────────────────────────────────────────
log ""
log "=== PHASE 1: VIDEO TRANSCRIPTION ==="

while IFS= read -r mp4; do
  dir=$(dirname "$mp4")
  base=$(basename "$mp4" .mp4)
  md="$dir/$base.md"

  if [ -f "$md" ]; then
    log "SKIP (exists): $base"
    continue
  fi

  # Guard: skip if no audio stream (GIFs exported as mp4, silent videos, corrupt files)
  if ! ffprobe -v error -select_streams a -show_entries stream=codec_type "$mp4" 2>/dev/null | /usr/bin/grep -q audio; then
    log "SKIP video (no audio stream): $base"
    continue
  fi

  ((TOTAL_VIDEO++))
  log "--- [VIDEO $TOTAL_VIDEO] $base ---"

  if [ "$DRY_RUN" = "--dry-run" ]; then
    log "DRY RUN: would transcribe: $base"
    continue
  fi

  log "Transcribing: $base"
  if /opt/homebrew/bin/python3 "$TRANSCRIBE_PY" "$mp4" "$md" >> "$LOG" 2>&1; then
    ((TRANSCRIBED++))
    BYTES=$(wc -c < "$md" | tr -d ' ')
    log "✅ Transcript: $base.md ($BYTES bytes)"
    sleep 2   # let OS reap ctranslate2 semaphores before next process

    # Post-transcription corrections (known faster-whisper mishears)
    sed -i '' 's/\bWAP\b/Whop/g' "$md"
    sed -i '' 's/body Tim'"'"'s/body temps/g' "$md"
    sed -i '' 's/body Tim\b/body temp/g' "$md"
    log "   Corrections applied (WAP→Whop, body Tim→body temp)"
  else
    ((FAILED++))
    log "❌ FAILED transcription: $base"
    continue
  fi

  # Embed transcript to LanceDB immediately after transcription
  log "Embedding: $base.md"
  if node "$INGEST_SCRIPT" "$md" >> "$LOG" 2>&1; then
    ((EMBEDDED++))
    log "✅ Embedded: $base.md"
  else
    ((FAILED++))
    log "❌ FAILED embed: $base.md"
  fi

done < <(find "$VAULT" -name "*.mp4" ! -path "*/system-docs/*" | sort)

log ""
log "=== PHASE 1 DONE: Transcribed=$TRANSCRIBED | Failed=$FAILED ==="

# ─────────────────────────────────────────────
# PHASE 2: PDF EXTRACTION (entire vault — books/, courses/, research/, etc.)
# pdftotext from poppler — must be installed (brew install poppler)
# ─────────────────────────────────────────────
log ""
log "=== PHASE 2: PDF EXTRACTION ==="

if ! command -v pdftotext &>/dev/null; then
  log "⚠️  pdftotext not found — skipping PDF extraction (run: brew install poppler)"
else
  while IFS= read -r pdf; do
    dir=$(dirname "$pdf")
    base=$(basename "$pdf" .pdf)
    md="$dir/$base.md"

    # Skip if .md already exists for this PDF
    if [ -f "$md" ]; then
      log "SKIP PDF (md exists): $base"
      continue
    fi

    SIZE=$(stat -f%z "$pdf")
    if [ "$SIZE" -gt 52428800 ]; then
      log "SKIP PDF (>50MB, ${SIZE}b): $base"
      continue
    fi

    ((TOTAL_PDF++))
    log "--- [PDF $TOTAL_PDF] $base ---"

    if [ "$DRY_RUN" = "--dry-run" ]; then
      log "DRY RUN: would extract: $base"
      continue
    fi

    log "Extracting PDF: $base"
    TMP_TXT="/tmp/pdf_extract_$$.txt"
    if pdftotext -layout "$pdf" "$TMP_TXT" 2>>"$LOG"; then
      WORDS=$(wc -w < "$TMP_TXT" | tr -d ' ')
      if [ "$WORDS" -lt 50 ]; then
        log "⚠️  PDF extracted but nearly empty ($WORDS words) — may be image-based: $base"
      fi

      # Write as markdown
      {
        echo "# $base"
        echo ""
        echo "_Extracted from PDF: $(basename "$pdf")_"
        echo ""
        cat "$TMP_TXT"
      } > "$md"
      rm -f "$TMP_TXT"

      ((PDF_EXTRACTED++))
      BYTES=$(wc -c < "$md" | tr -d ' ')
      log "✅ PDF extracted: $base.md ($BYTES bytes, $WORDS words)"

      # Embed to LanceDB
      log "Embedding PDF: $base.md"
      if node "$INGEST_SCRIPT" "$md" >> "$LOG" 2>&1; then
        ((EMBEDDED++))
        log "✅ Embedded PDF: $base.md"
      else
        ((FAILED++))
        log "❌ FAILED embed PDF: $base.md"
      fi
    else
      rm -f "$TMP_TXT"
      ((FAILED++))
      log "❌ FAILED PDF extraction: $base"
    fi

  done < <(find "$VAULT" -name "*.pdf" ! -name '._*' ! -path "*/system-docs/*" | sort)
fi

log ""
log "=== PHASE 2 DONE: PDF_extracted=$PDF_EXTRACTED | Failed+=from above ==="

# ─────────────────────────────────────────────
# PHASE 2.6: ADDITIONAL FILE TYPE EXTRACTION
# Handles: .docx (python-docx), .doc (textutil), .xlsx (openpyxl),
#           .csv and .txt (plaintext)
# Skips with log warning: .xls, .pptx, .epub (no extractor available)
# Tools verified installed: textutil, python-docx 1.2.0, openpyxl 3.1.5
# ─────────────────────────────────────────────
log ""
log "=== PHASE 2.6: ADDITIONAL FILE TYPE EXTRACTION ==="

# ── .docx via python-docx ──
if ! /opt/homebrew/bin/python3 -c 'import docx' 2>/dev/null; then
  log "⚠️  SKIP docx (python-docx not importable)"
else
  while IFS= read -r docfile; do
    dir=$(dirname "$docfile")
    stem=$(basename "$docfile" .docx)
    md="$dir/$stem.md"
    [ -f "$md" ] && { log "SKIP docx (md exists): $stem"; continue; }
    SIZE=$(stat -f%z "$docfile")
    if [ "$SIZE" -gt 52428800 ]; then
      log "SKIP docx (>50MB, ${SIZE}b): $stem"
      continue
    fi
    ((TOTAL_EXTRA++))
    log "--- [DOCX] $(basename "$docfile") ---"
    [ "$DRY_RUN" = "--dry-run" ] && { log "DRY RUN: $(basename "$docfile")"; continue; }
    TMP_TXT="/tmp/extra_extract_$$.txt"
    /opt/homebrew/bin/python3 - "$docfile" "$TMP_TXT" <<'PYEOF' 2>>"$LOG"
import sys
from docx import Document
doc = Document(sys.argv[1])
with open(sys.argv[2], 'w') as out:
    for para in doc.paragraphs:
        if para.text.strip():
            out.write(para.text + '\n')
PYEOF
    if [ -s "$TMP_TXT" ]; then
      WORDS=$(wc -w < "$TMP_TXT" | tr -d ' ')
      { echo "# $stem"; echo ""; echo "_Extracted from: $(basename "$docfile")_"; echo ""; cat "$TMP_TXT"; } > "$md"
      rm -f "$TMP_TXT"
      ((EXTRA_EXTRACTED++))
      BYTES=$(wc -c < "$md" | tr -d ' ')
      log "✅ DOCX extracted: $stem.md ($BYTES bytes, $WORDS words)"
      if node "$INGEST_SCRIPT" "$md" >> "$LOG" 2>&1; then
        ((EMBEDDED++)); log "✅ Embedded: $stem.md"
      else
        ((FAILED++)); log "❌ FAILED embed: $stem.md"
      fi
    else
      rm -f "$TMP_TXT"; ((FAILED++))
      log "❌ FAILED DOCX extraction: $(basename "$docfile")"
    fi
  done < <(find "$VAULT" -name "*.docx" ! -path "*/system-docs/*" | sort)
fi

# ── .doc via textutil (macOS native) ──
if ! command -v textutil &>/dev/null; then
  log "⚠️  SKIP doc (textutil not found)"
else
  while IFS= read -r docfile; do
    dir=$(dirname "$docfile")
    stem=$(basename "$docfile" .doc)
    md="$dir/$stem.md"
    [ -f "$md" ] && { log "SKIP doc (md exists): $stem"; continue; }
    SIZE=$(stat -f%z "$docfile")
    if [ "$SIZE" -gt 52428800 ]; then
      log "SKIP doc (>50MB, ${SIZE}b): $stem"
      continue
    fi
    ((TOTAL_EXTRA++))
    log "--- [DOC] $(basename "$docfile") ---"
    [ "$DRY_RUN" = "--dry-run" ] && { log "DRY RUN: $(basename "$docfile")"; continue; }
    TMP_TXT="/tmp/extra_extract_$$.txt"
    if textutil -convert txt -output "$TMP_TXT" "$docfile" 2>>"$LOG"; then
      WORDS=$(wc -w < "$TMP_TXT" | tr -d ' ')
      { echo "# $stem"; echo ""; echo "_Extracted from: $(basename "$docfile")_"; echo ""; cat "$TMP_TXT"; } > "$md"
      rm -f "$TMP_TXT"
      ((EXTRA_EXTRACTED++))
      BYTES=$(wc -c < "$md" | tr -d ' ')
      log "✅ DOC extracted: $stem.md ($BYTES bytes, $WORDS words)"
      if node "$INGEST_SCRIPT" "$md" >> "$LOG" 2>&1; then
        ((EMBEDDED++)); log "✅ Embedded: $stem.md"
      else
        ((FAILED++)); log "❌ FAILED embed: $stem.md"
      fi
    else
      rm -f "$TMP_TXT"; ((FAILED++))
      log "❌ FAILED DOC extraction: $(basename "$docfile")"
    fi
  done < <(find "$VAULT" -name "*.doc" ! -path "*/system-docs/*" | sort)
fi

# ── .xlsx via openpyxl ──
if ! /opt/homebrew/bin/python3 -c 'import openpyxl' 2>/dev/null; then
  log "⚠️  SKIP xlsx (openpyxl not importable)"
else
  while IFS= read -r xlfile; do
    dir=$(dirname "$xlfile")
    stem=$(basename "$xlfile" .xlsx)
    md="$dir/$stem.md"
    [ -f "$md" ] && { log "SKIP xlsx (md exists): $stem"; continue; }
    SIZE=$(stat -f%z "$xlfile")
    if [ "$SIZE" -gt 52428800 ]; then
      log "SKIP xlsx (>50MB, ${SIZE}b): $stem"
      continue
    fi
    ((TOTAL_EXTRA++))
    log "--- [XLSX] $(basename "$xlfile") ---"
    [ "$DRY_RUN" = "--dry-run" ] && { log "DRY RUN: $(basename "$xlfile")"; continue; }
    TMP_TXT="/tmp/extra_extract_$$.txt"
    /opt/homebrew/bin/python3 - "$xlfile" "$TMP_TXT" <<'PYEOF' 2>>"$LOG"
import sys, openpyxl
wb = openpyxl.load_workbook(sys.argv[1], read_only=True, data_only=True)
with open(sys.argv[2], 'w') as out:
    for sheet in wb.sheetnames:
        ws = wb[sheet]
        out.write(f'## Sheet: {sheet}\n\n')
        for row in ws.iter_rows(values_only=True):
            line = '\t'.join(str(c) if c is not None else '' for c in row)
            if line.strip():
                out.write(line + '\n')
        out.write('\n')
PYEOF
    if [ -s "$TMP_TXT" ]; then
      WORDS=$(wc -w < "$TMP_TXT" | tr -d ' ')
      { echo "# $stem"; echo ""; echo "_Extracted from: $(basename "$xlfile")_"; echo ""; cat "$TMP_TXT"; } > "$md"
      rm -f "$TMP_TXT"
      ((EXTRA_EXTRACTED++))
      BYTES=$(wc -c < "$md" | tr -d ' ')
      log "✅ XLSX extracted: $stem.md ($BYTES bytes, $WORDS words)"
      if node "$INGEST_SCRIPT" "$md" >> "$LOG" 2>&1; then
        ((EMBEDDED++)); log "✅ Embedded: $stem.md"
      else
        ((FAILED++)); log "❌ FAILED embed: $stem.md"
      fi
    else
      rm -f "$TMP_TXT"; ((FAILED++))
      log "❌ FAILED XLSX extraction: $(basename "$xlfile")"
    fi
  done < <(find "$VAULT" -name "*.xlsx" ! -path "*/system-docs/*" | sort)
fi

# ── .xls — openpyxl cannot read legacy .xls format. Skip. ──
XLS_COUNT=$(find "$VAULT" -name "*.xls" ! -path "*/system-docs/*" | wc -l | tr -d ' ')
[ "$XLS_COUNT" -gt 0 ] && log "⚠️  SKIP $XLS_COUNT .xls file(s) — openpyxl does not support legacy .xls (install xlrd or convert to .xlsx first)"

# ── .csv — plaintext, embed directly ──
while IFS= read -r csvfile; do
  dir=$(dirname "$csvfile")
  stem=$(basename "$csvfile" .csv)
  md="$dir/$stem.md"
  [ -f "$md" ] && { log "SKIP csv (md exists): $stem"; continue; }
  SIZE=$(stat -f%z "$csvfile")
  if [ "$SIZE" -gt 52428800 ]; then
    log "SKIP csv (>50MB, ${SIZE}b): $stem"
    continue
  fi
  ((TOTAL_EXTRA++))
  log "--- [CSV] $(basename "$csvfile") ---"
  [ "$DRY_RUN" = "--dry-run" ] && { log "DRY RUN: $(basename "$csvfile")"; continue; }
  WORDS=$(wc -w < "$csvfile" | tr -d ' ')
  { echo "# $stem"; echo ""; echo "_Extracted from: $(basename "$csvfile")_"; echo ""; cat "$csvfile"; } > "$md"
  ((EXTRA_EXTRACTED++))
  BYTES=$(wc -c < "$md" | tr -d ' ')
  log "✅ CSV extracted: $stem.md ($BYTES bytes, $WORDS words)"
  if node "$INGEST_SCRIPT" "$md" >> "$LOG" 2>&1; then
    ((EMBEDDED++)); log "✅ Embedded: $stem.md"
  else
    ((FAILED++)); log "❌ FAILED embed: $stem.md"
  fi
done < <(find "$VAULT" -name "*.csv" ! -path "*/system-docs/*" | sort)

# ── .txt — plaintext, embed directly ──
while IFS= read -r txtfile; do
  dir=$(dirname "$txtfile")
  stem=$(basename "$txtfile" .txt)
  md="$dir/$stem.md"
  [ -f "$md" ] && { log "SKIP txt (md exists): $stem"; continue; }
  SIZE=$(stat -f%z "$txtfile")
  if [ "$SIZE" -gt 52428800 ]; then
    log "SKIP txt (>50MB, ${SIZE}b): $stem"
    continue
  fi
  file --mime-type "$txtfile" | grep -q 'text/' || { log "SKIP txt (not text/*): $stem"; continue; }
  ((TOTAL_EXTRA++))
  log "--- [TXT] $(basename "$txtfile") ---"
  [ "$DRY_RUN" = "--dry-run" ] && { log "DRY RUN: $(basename "$txtfile")"; continue; }
  WORDS=$(wc -w < "$txtfile" | tr -d ' ')
  { echo "# $stem"; echo ""; echo "_Extracted from: $(basename "$txtfile")_"; echo ""; cat "$txtfile"; } > "$md"
  ((EXTRA_EXTRACTED++))
  BYTES=$(wc -c < "$md" | tr -d ' ')
  log "✅ TXT extracted: $stem.md ($BYTES bytes, $WORDS words)"
  if node "$INGEST_SCRIPT" "$md" >> "$LOG" 2>&1; then
    ((EMBEDDED++)); log "✅ Embedded: $stem.md"
  else
    ((FAILED++)); log "❌ FAILED embed: $stem.md"
  fi
done < <(find "$VAULT" -name "*.txt" ! -path "*/system-docs/*" | sort)

# ── .mp3 via faster-whisper (same model + script as Phase 1 video) ──
while IFS= read -r mp3; do
  dir=$(dirname "$mp3")
  base=$(basename "$mp3" .mp3)
  md="$dir/$base.md"

  if [ -f "$md" ]; then
    log "SKIP mp3 (md exists): $base"
    continue
  fi

  SIZE=$(stat -f%z "$mp3")
  if [ "$SIZE" -gt 5368709120 ]; then
    log "SKIP mp3 (>5GB, ${SIZE}b): $base"
    continue
  fi

  ((TOTAL_MP3++))
  log "--- [MP3 $TOTAL_MP3] $base ---"

  if [ "$DRY_RUN" = "--dry-run" ]; then
    log "DRY RUN: would transcribe: $base"
    continue
  fi

  log "Transcribing: $base"
  if /opt/homebrew/bin/python3 "$TRANSCRIBE_PY" "$mp3" "$md" >> "$LOG" 2>&1; then
    ((TRANSCRIBED_MP3++))
    BYTES=$(wc -c < "$md" | tr -d ' ')
    log "✅ Transcript: $base.md ($BYTES bytes)"
    sleep 2

    # Post-transcription corrections (same as Phase 1)
    sed -i '' 's/\bWAP\b/Whop/g' "$md"
    sed -i '' 's/body Tim'"'"'s/body temps/g' "$md"
    sed -i '' 's/body Tim\b/body temp/g' "$md"
    log "   Corrections applied (WAP→Whop, body Tim→body temp)"
  else
    ((FAILED++))
    log "❌ FAILED transcription: $base"
    continue
  fi

  log "Embedding: $base.md"
  if node "$INGEST_SCRIPT" "$md" >> "$LOG" 2>&1; then
    ((EMBEDDED++))
    log "✅ Embedded: $base.md"
  else
    ((FAILED++))
    log "❌ FAILED embed: $base.md"
  fi

done < <(find "$VAULT" -name "*.mp3" ! -path "*/system-docs/*" | sort)

# ── .pptx — python-pptx not installed. Skip. ──
PPTX_COUNT=$(find "$VAULT" -name "*.pptx" ! -path "*/system-docs/*" | wc -l | tr -d ' ')
[ "$PPTX_COUNT" -gt 0 ] && log "⚠️  SKIP $PPTX_COUNT .pptx file(s) — python-pptx not installed (pip install python-pptx to enable)"

# ── .epub — no extractor available. Skip. ──
EPUB_COUNT=$(find "$VAULT" -name "*.epub" ! -path "*/system-docs/*" | wc -l | tr -d ' ')
[ "$EPUB_COUNT" -gt 0 ] && log "⚠️  SKIP $EPUB_COUNT .epub file(s) — no epub extractor available (pip install ebooklib to enable)"

log "=== PHASE 2.6 DONE: extra_extracted=$EXTRA_EXTRACTED / $TOTAL_EXTRA ==="

# ─────────────────────────────────────────────
# PHASE 3: EMBED EXISTING .md FILES NOT YET IN LANCEDB
# This handles .md files that were already in vault but never embedded
# Strategy: attempt embed for all .md in courses/ — ingest script is idempotent
# on IDs derived from file path, so duplicates are handled via upsert
# ─────────────────────────────────────────────
log ""
log "=== PHASE 3: EMBED NEW .md FILES (courses, business, research) ==="

NEW_MD_COUNT=0
while IFS= read -r md; do
  ((NEW_MD_COUNT++))
  if [ "$DRY_RUN" = "--dry-run" ]; then
    log "DRY RUN: would embed: $(basename "$md")"
    continue
  fi
  if node "$INGEST_SCRIPT" "$md" >> "$LOG" 2>&1; then
    ((EMBEDDED++))
  else
    ((FAILED++))
    log "❌ FAILED embed: $md"
  fi
done < <(find "$VAULT/courses/Elite Coaching Academy Mentorship" \
              "$VAULT/courses/J3University" \
              "$VAULT/business" \
              "$VAULT/research" \
              "$VAULT/coaching-method" \
         -name "*.md" 2>/dev/null | sort)

log "=== PHASE 3 DONE: $NEW_MD_COUNT .md files processed for embed ==="

# ─────────────────────────────────────────────
# PHASE 4: qmd update — ONCE, at the end
# Per C001: never run inside a loop
# ─────────────────────────────────────────────
log ""
log "=== PHASE 4: qmd update (single pass) ==="
cd "$VAULT" && /Users/openclaw/.cargo/bin/qmd update >> "$LOG" 2>&1
QMD_EXIT=$?
log "=== qmd update done (exit $QMD_EXIT) ==="

# ─────────────────────────────────────────────
# SUMMARY
# ─────────────────────────────────────────────
END_TIME=$(date +%s)
ELAPSED=$(( (END_TIME - START_TIME) / 60 ))

log ""
log "=========================================="
log "=== BATCH COMPLETE ==="
log "Videos transcribed: $TRANSCRIBED / $TOTAL_VIDEO"
log "PDFs extracted: $PDF_EXTRACTED / $TOTAL_PDF"
log "Total embedded: $EMBEDDED"
log "Failures: $FAILED"
log "Elapsed: ${ELAPSED} min"
log "=========================================="
