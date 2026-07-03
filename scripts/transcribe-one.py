#!/usr/bin/python3
"""
transcribe-one.py <input_video_or_audio> <output_md>
Transcribes a single file using faster-whisper distil-large-v3.5, CPU int8.
Writes full transcript as markdown.
"""
import sys, time, signal, gc
from faster_whisper import WhisperModel

model = None

def cleanup(signum=None, frame=None):
    global model
    try:
        del model
        gc.collect()
    except Exception:
        pass
    sys.exit(1 if signum else 0)

signal.signal(signal.SIGTERM, cleanup)
signal.signal(signal.SIGINT, cleanup)

if len(sys.argv) != 3:
    print("Usage: transcribe-one.py <input> <output.md>")
    sys.exit(1)

input_path = sys.argv[1]
output_path = sys.argv[2]

print(f"Loading model distil-large-v3.5 (CPU int8)...", flush=True)
t0 = time.time()
model = WhisperModel("distil-large-v3.5", device="cpu", compute_type="int8")
print(f"Model loaded in {time.time()-t0:.1f}s", flush=True)


print(f"Transcribing: {input_path}", flush=True)
t1 = time.time()
segments, info = model.transcribe(
    input_path,
    language="en",
    condition_on_previous_text=False,
    vad_filter=True
)

lines = []
word_count = 0
for seg in segments:
    text = seg.text.strip()
    if text:
        lines.append(text)
        word_count += len(text.split())

elapsed = time.time() - t1
duration = info.duration

# Write markdown
title = output_path.split("/")[-1].replace(".md", "")
with open(output_path, "w") as f:
    f.write(f"# {title}\n\n")
    f.write(f"_Transcribed by faster-whisper distil-large-v3.5 | Duration: {duration/60:.1f} min | Words: {word_count}_\n\n")
    f.write("\n".join(lines))
    f.write("\n")

print(f"Done: {word_count} words, {duration/60:.1f} min audio, {elapsed/60:.1f} min elapsed", flush=True)

# Explicit cleanup to release ctranslate2 semaphores before process exit
del model
gc.collect()
