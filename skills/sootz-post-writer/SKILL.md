---
name: sootz-post-writer
description: Repeatable Sootz post-writing process for creating grounded X long-form native posts from the Coach Sootz knowledge vault. Use when asked to write, draft, revise, or produce a Sootz/Bence-style post from vault source material, especially when the user expects qmd search, source-grounded claims, Sootz voice, source mapping, internal rationale, and QC audit output.
---

# Sootz Post Writer

## Required Process

Follow this process in exact order. Do not improvise, skip, reorder, or substitute tools.

Model routing note:

- Use the cheapest/fastest reachable model for `SEARCH` and `GROUND` when model routing is available.
- Use the strongest reachable model for `DRAFT`, `SELF-QC`, and the final `DIFF-LOOP` gate.
- Current reachable assignment from Hermes config: `gpt-5.5` via `openai-codex` is the active and strongest confirmed route. No cheaper alternate route is confirmed in config, so use `gpt-5.5` for all steps until a cheaper reachable model is configured.

### 0. RESOLVE STRATEGY

Read:

`/Users/openclaw/coach-sootz/knowledge-vault/content-skill-graph/index.md`

Use its decision nodes before drafting. Every post must resolve:

- Avatar
- Pillar
- Funnel role
- Hook lane
- Format
- Platform

FORMAT (current production rule):

- Default output is a single long-form native X post. This is the Week 1 production format.
- Shape follows the locked two-shape system, chosen by content type:
  - Single (micro-article, one-liner, or quote card): manifestos, identity, personal, sharp position takes. This is the Week 1 default.
  - Sequential (X thread, or IG carousel): mechanism breakdowns, lead-gen, step-contrarians. Available when the content type clearly calls for it or when I explicitly request it.
- Do not auto-generate threads or carousels by default. Single long-form X post unless content type or my instruction says otherwise.
- Carousels and reels are downstream repurposing from strong X posts, out of scope for this skill.

### 1. SEARCH

Run qmd to find source material. Use 2-3 different qmd queries, not one, and fuse the results with judgment.

```bash
cd /Users/openclaw/coach-sootz/knowledge-vault && /Users/openclaw/.cargo/bin/qmd search "query" --limit 5
```

Replace `"query"` with the user's topic, close variants, or the most faithful search phrases from the request.

Rules:

- Use only `qmd search` for vault discovery.
- Never use `qmd embed`, `qmd vsearch`, or `qmd ask`.
- Treat qmd results as doc IDs and slugs, not file paths.
- To read a returned doc, open its slug path under `/Users/openclaw/coach-sootz/knowledge-vault`.
- Prefer sources that fit the resolved avatar, pillar, funnel role, hook lane, format, and platform.

Source hierarchy for conflicts:

1. ECA / M.A.R.C.H wins first.
2. J3University wins next.
3. All other sources follow.
4. Cory_Fit is angle/pressure only, never authority over ECA or J3University.

### 2. GROUND

Read the actual documents returned by the search before drafting.

Rules:

- Every factual claim in the post must trace to a vault document actually read during this run.
- If the read vault documents do not support a claim, leave it out.
- If the vault genuinely lacks a source for a claim that matters, tag it `[NEEDS BENCE TAKE]` instead of silently dropping it.
- Never use model training knowledge, memory, generic fitness knowledge, or outside sources for factual claims.
- Use only the documents read from the vault as the factual basis.
- Apply the source hierarchy when documents conflict.
- No plagiarism: the vault contains source material the user does not own, including YouTube transcripts, article copies, and course materials from J3University, ECA, Cory_Fit, and others. Vault documents are for facts and mechanisms only. Never copy wording, phrasing, sentence structure, or distinctive expressions from any transcript, article, or course document. Always rewrite every claim fully in the user's own voice. If you cannot express a fact without closely mirroring the source wording, rewrite it until it is original. This is a hard rule.

### 3. DRAFT

Write in the user's voice using these vault voice files:

1. `/Users/openclaw/coach-sootz/knowledge-vault/content-skill-graph/voice/bence-voice.md`
2. `/Users/openclaw/coach-sootz/knowledge-vault/content-skill-graph/voice/brand-voice.md`
3. `/Users/openclaw/coach-sootz/knowledge-vault/content-skill-graph/voice/banned-patterns.md`

Rules:

- Read these files before drafting.
- `bence-voice.md` wins all voice conflicts.
- Apply `brand-voice.md` and `banned-patterns.md` unless they conflict with `bence-voice.md`.
- Draft only one publishable post: a single X long-form native post.
- Hormone honesty: when any hormone mechanism appears, including cortisol, thyroid, adrenal, testosterone, or similar mechanisms, use it only as an honest diagnostic signal. Never use hormone language as fear-leverage, never imply a problem to push a purchase, and never overstate or sensationalize. Many low-quality coaches weaponize cortisol and thyroid fear to sell. The user's brand is the opposite. In Week 1 specifically, keep hormone mechanisms minimal and behavioral. This is a hard rule.

### 4. SELF-QC

Check the draft against:

`/Users/openclaw/coach-sootz/knowledge-vault/content-skill-graph/engine/qc-rubric.md`

Also check against the section 8 gates in:

`/Users/openclaw/coach-sootz/knowledge-vault/content-skill-graph/voice/bence-voice.md`

Hard rules:

- No em dashes anywhere.
- No cross-sentence negation reversal. Do not use `not X, it's Y`, including when split across sentences.
- No fabrication.
- Specificity floor must be met.
- Hormone honesty must pass: when any hormone mechanism appears, including cortisol, thyroid, adrenal, testosterone, or similar mechanisms, it must be used only as an honest diagnostic signal. It must not create fear-leverage, imply a problem to push a purchase, overstate, or sensationalize. In Week 1 specifically, hormone mechanisms must stay minimal and behavioral.
- Full `qc-rubric.md` must pass.
- `bence-voice.md` section 8 gates must pass:
  - Two gears.
  - Forward, not staged.
  - Not over-smooth.
  - Voice signatures present.
  - Grammar dial.
  - Compliance/PED hard-fail.
  - No fabricated specifics.
  - Soft-ban vocab.
  - Hook test.
  - One-topic.
  - Character thresholds.
  - Bookmark-worthy line.
  - Native text.
  - No links.
  - Hashtag count.

Revise the draft until it passes the QC rubric and all hard rules.

### 5. DIFF-LOOP GATE

Run the real pre-publish quality gate from:

File: `/Users/openclaw/coach-sootz/knowledge-vault/content-skill-graph/engine/diff-loop.md`

Rules:

- Run this after the draft and `SELF-QC`, before output.
- Use the diff-loop exactly as defined in `diff-loop.md`:
  1. Run the `banned-patterns` check.
  2. Score `qc-rubric.md` across all 10 dimensions.
  3. Check platform fit against the target platform rules.
  4. Run the manual voice check.
  5. Log the result and ship or rewrite.
- Enforce the priority thresholds from `diff-loop.md`: Accuracy 9-10 always, Brand Fit at least 8, Ethical Risk at least 7, and Clarity at least 8.
- If the diff-loop verdict is `Revise` or `Rework`, perform only the targeted rewrite required by the failed dimension or gate, then rerun the diff-loop.
- Do not output the final response until the diff-loop verdict is `Ship`.
- Include the diff-loop log in the QC audit.

### 6. OUTPUT

Return the response in this order:

1. The draft.
2. The internal rationale block, separate from the post body and never part of the publishable post.
3. A source map that maps each factual claim to its vault document.
4. The QC audit, including the diff-loop log.

The internal rationale block must include:

- SOURCE
- LOGIC
- LIKELY PUSHBACK
- UNSURE

The source map must be specific enough that the user can see which read document supports each claim.
