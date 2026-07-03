#!/usr/bin/env bash
set -uo pipefail
SUMMARY="/Users/openclaw/.openclaw/workspace/ingest-queues/auto/SUMMARY.md"
MSG="$(/usr/bin/python3 - "$SUMMARY" <<'PY'
import sys,re
p=sys.argv[1]
try: txt=open(p).read()
except FileNotFoundError: sys.exit(0)
blocks=re.split(r'\n## ', txt.strip())
if not blocks or not blocks[-1].strip(): sys.exit(0)
b=blocks[-1]
if not b.startswith('20'): b='## '+b
lines=b.splitlines()
date=lines[0].replace('## ','').strip()
d={}
for line in lines[1:]:
    m=re.match(r'- ([^:]+):\s*(.*)', line)
    if m: d[m.group(1)]=m.group(2)
print(f"🌙 Nightly knowledge ingest — {date}\nFiles ingested: {d.get('files_ingested','0')}\nChunks added: {d.get('chunks_added','0')}\nTop pillars: {d.get('top_pillars','none')}\nFailures: {d.get('files_failed','0')}")
PY
)"
[ -n "${MSG}" ] || exit 0
/Users/openclaw/.npm-global/bin/openclaw message send --channel telegram --target TELEGRAM_TARGET_ID --text "${MSG}" >/tmp/auto-ingest-morning-report.log 2>&1 || true
