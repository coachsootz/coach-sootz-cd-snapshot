---
name: "vault-filing-protocol"
description: "Filing files into knowledge-vault with qmd verification."
---

# vault-filing-protocol

Trigger: filing any file into `knowledge-vault`.

Steps:
1. Verify the source exists at the named Downloads path.
2. If missing, say `NOT FOUND` once and stop.
3. Move the file to the requested target vault directory.
4. For single-file updates, run `qmd update` in the foreground exactly once.
5. Verify the filed doc with two term sets drawn from the doc's own words.
6. Do not use comma'd numbers in qmd verification terms; FTS5 breaks on punctuation-heavy terms.
7. Report only the final path and both qmd hits.

Guardrails:
- Do not change unrelated files.
- Do not run background qmd updates.
- Do not invent verification terms before reading the document.
