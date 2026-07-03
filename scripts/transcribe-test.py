#!/usr/bin/env python3
"""
Quick test: distil-large-v3.5 on MPS, first 60s of a video.
"""
from faster_whisper import WhisperModel
import time, sys

TEST_FILE = "/Users/openclaw/coach-sootz/knowledge-vault/courses/Elite Coaching Academy Mentorship/02 - Learn/01 - M.A.R.C.H/Analyzing Research MasterclassMasterclass Pt 1.mp4"

print("Loading model: distil-large-v3.5, device=auto...", flush=True)
t0 = time.time()
model = WhisperModel("distil-large-v3.5", device="auto", compute_type="auto")
print(f"Model loaded in {time.time()-t0:.1f}s", flush=True)

print("Transcribing (language=en)...", flush=True)
t1 = time.time()
segments, info = model.transcribe(TEST_FILE, language="en", condition_on_previous_text=False)

count = 0
for seg in segments:
    print(f"  [{seg.start:.1f}s] {seg.text[:100]}", flush=True)
    count += 1
    if seg.start >= 60:
        break

elapsed = time.time() - t1
print(f"\n{count} segments in {elapsed:.1f}s", flush=True)
print(f"Duration detected: {info.duration:.1f}s", flush=True)
print("TEST DONE", flush=True)
