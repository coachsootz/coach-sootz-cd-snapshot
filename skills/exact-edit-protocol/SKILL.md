---
name: "exact-edit-protocol"
description: "Exact live-read edits for existing vault/config docs."
---

# exact-edit-protocol

Trigger: any edit to an existing vault or config document.

Steps:
1. Read the live target file first.
2. Identify the exact old text to replace and the exact new text requested.
3. Use a structured edit tool with exact `oldText` / `newText` semantics.
4. Stop on mismatch.
5. Never retry with regex, broad search-replace, or gsub.
6. After the edit, report the diff of what changed.

Guardrails:
- Do not make adjacent cleanup edits.
- Do not normalize wording unless explicitly requested.
- Do not claim complete until the changed text is verified from disk.
