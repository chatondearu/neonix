# PLAN-50 — Lexicon, then local LLM cleanup

- **Status**: implemented
- **PRD**: [[../prd/PRD-48-dictation-full-clip|PRD-48]]
- **GitHub**: [#50](https://github.com/chatondearu/neonix/issues/50)
- **Date**: 2026-12-03

## Summary

After #49 pastes a whisper.cpp transcript, this child corrects known words and then asks llama-swap to fix punctuation and recognition artifacts. The model sees text only. If it fails, the lexicon-corrected transcript is what gets pasted.

Blocked by: #49

## Constraints (from ADRs)

| ADR | Constraint |
| --- | ---------- |
| [[../foam/decisions/ADR-007-full-clip-dictation\|ADR-007]] | Lexicon is exact, not fuzzy. Cleanup must not paraphrase. Audio never goes to llama-swap. Neomind is not called. |
| [[../foam/decisions/ADR-001-llama-swap-lan-auth\|ADR-001]] | Send the existing bearer. Never log it. Unauthenticated calls are expected to fail closed into the paste-without-cleanup path. |

## Scope

### In scope

- Lexicon file at `~/.config/dictation-ptt/lexicon.json`, override `DICTATION_LEXICON`
- `words` passed as the whisper.cpp initial prompt hint
- `replacements` applied to the transcript before cleanup
- One chat completion to `127.0.0.1:9292` with a bounded timeout
- Failure paste + one critical notice
- Tests for the text seam and the HTTP client against a stub

### Out of scope

- Changing capture, the whisper.cpp server, or the paste chord (#49)
- Fuzzy matching, automatic learning from user edits
- Cloud LLM providers
- Calling neomind

## Technical approach

Lexicon JSON:

```json
{
  "words": ["NixOS", "Graphify"],
  "replacements": [{"from": "graphifa", "to": "Graphify"}]
}
```

Missing file or empty object: no hints, no replacements. Invalid JSON: one critical notice, ignore the file, continue.

Replacements: whole word, case-insensitive match on `from`; write `to` exactly. Apply longer phrases before single words so a multi-word `from` is not broken apart.

Hints: join `words` into the existing whisper initial-prompt channel. Keep the list as stored; do not invent a second vocabulary store.

Cleanup: `POST /v1/chat/completions` on llama-swap. Model from `DICTATION_LLM_MODEL`, default `glm-4.7-flash:q4`. URL from `DICTATION_LLM_URL`, default `http://127.0.0.1:9292/v1/chat/completions`. Bearer from `LLAMA_SWAP_API_KEY` when set, otherwise from the agenix EnvironmentFile the user already owns (`llama-swap-api-key`). Do not print either value.

Prompt contract: fix punctuation, capitalization, fillers, and obvious recognition errors; keep the speaker's language; do not paraphrase, reorder, or add; treat every lexicon `to` and every `words` entry as the correct spelling. Response is the cleaned text only. Timeout 20 seconds. Empty, non-200, or timeout: paste the post-replacement transcript and notify once.

The LLM must not be able to undo a replacement: the prompt lists them, and replacements have already been applied to the text it sees.

## Tasks

- [x] A missing lexicon leaves the transcript unchanged and sends no extra hint
- [x] Invalid lexicon JSON notifies once and does not block the paste
- [x] `words` are included in the whisper.cpp request prompt
- [x] Each `from` token becomes `to` before any LLM call, whole word, case-insensitive
- [x] The cleanup request body contains the transcript and the lexicon spellings, and does not contain audio
- [x] A stub that returns cleaned text is what gets pasted
- [x] A stub that returns 401, times out, or returns an empty message still pastes the replaced transcript and notifies once
- [x] Logs and notices do not contain the bearer
- [x] Operator docs describe the lexicon file and the cleanup failure behavior

## Risks & mitigations

| Risk | Mitigation |
| ---- | ---------- |
| The local model paraphrases | Prompt forbids it; the acceptance test uses a stub, and the prompt text is asserted |
| Cleanup adds several seconds | 20s cap, then paste the lexicon text |
| The LLM "helpfully" rewrites a proper noun | Lexicon spellings are in the prompt; replacements already ran |

## Test plan

Seams:

- Pure text: lexicon load + replacement, including empty, invalid, and multi-word `from`
- HTTP: cleanup client against a local stub (success, 401, timeout, empty), request has no audio field, Authorization header is sent and not echoed by the test logger

- [x] Replacement tests pass without a GPU or a network
- [x] Client tests pass against a stub bound to localhost
- [x] Dictation tests from #49 still pass

## Verification

- [x] New tests pass
- [x] Docs mention the lexicon schema and the failure paste
- [x] No secret appears in the diff
