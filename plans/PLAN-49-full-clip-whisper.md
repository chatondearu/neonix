# PLAN-49 — Transcribe the full clip with warm whisper.cpp

- **Status**: implemented
- **PRD**: [[../prd/PRD-48-dictation-full-clip|PRD-48]]
- **GitHub**: [#49](https://github.com/chatondearu/neonix/issues/49)
- **Date**: 2026-12-03

## Summary

`auto` / `stream` today start `whisper-stream` and paste a stitched window. This child records the press with PipeWire only and, on release, transcribes that file with the whisper.cpp server that is already resident on the GPU. It pastes at focus and puts the previous clipboard back. Lexicon and LLM cleanup are #50.

## Constraints (from ADRs)

| ADR | Constraint |
| --- | ---------- |
| [[../foam/decisions/ADR-007-full-clip-dictation\|ADR-007]] | Happy path is one local clip, then whisper.cpp. Do not start `whisper-stream`. Do not enable Wyoming faster-whisper or Parakeet. |
| [[../foam/decisions/ADR-006-ptt-streaming-whisper-stream\|ADR-006]] | Historical. Its streaming happy path is superseded by ADR-007. Do not extend it. |
| [[../foam/decisions/ADR-001-llama-swap-lan-auth\|ADR-001]] | Out of scope here. Do not send audio anywhere but localhost whisper.cpp. |

## Scope

### In scope

- `start` / `stop` / `toggle` record one microphone clip and do not launch `whisper-stream` when `DICTATION_STT` is `auto` or `stream`
- `stop` transcribes that clip with the existing localhost whisper.cpp HTTP client and pastes
- Save the clipboard, paste with the existing chord, restore the saved clipboard
- Disable the `wyoming-faster-whisper` and `parakeet-asr` units
- Operator docs (`doc/dictation-ptt.md` and the dictation README) describe the new happy path
- Tests that lock the seam below

### Out of scope

- Lexicon file, prompt hints, replacements (#50)
- llama-swap cleanup (#50)
- Meeting capture, cloud STT, VAD
- Removing the `whisper-cpp` package or the `whisper-cpp-asr` unit

## Technical approach

Keep the current PipeWire recording used by the silence and duration watchers. On release, pass that wav to the whisper.cpp transcriber already used by `DICTATION_STT=whisper` (default base `http://127.0.0.1:10311`). Delete the `whisper-stream` session from the `auto` / `stream` path rather than leaving it unused beside the HTTP call.

Clipboard: read the current clipboard before `wl-copy`, paste with `wtype` as today (`Ctrl+Shift+V`), then write the saved value back. An empty prior clipboard is restored as empty.

Nix: stop enabling `services.wyoming.faster-whisper` and the Parakeet system unit so those processes are not part of a boot. Leave the whisper.cpp ASR unit in place.

Explicit `parakeet` and `wyoming` modes called services that will no longer be running. Remove those modes from the router so a typo cannot look like a silent failure. `DICTATION_STT=whisper` may remain as an alias of the same HTTP path.

## Tasks

- [x] `auto` and `stream` capture audio and never spawn `whisper-stream` (acceptance: a start/stop with a stub transcriber does not exec that binary)
- [x] Release transcribes the captured wav via the whisper.cpp HTTP client and pastes the returned text
- [x] The clipboard value from before the paste is the clipboard value after the paste
- [x] Mic failure, empty capture, missing paste tools, and transcriber failure still notify at critical urgency; success does not notify
- [x] Nix evaluation no longer enables Wyoming faster-whisper or Parakeet; whisper.cpp ASR stays enabled
- [x] Operator docs match ADR-007 for the happy path
- [x] Existing dictation tests pass, updated where they assumed streaming

## Risks & mitigations

| Risk | Mitigation |
| ---- | ---------- |
| Release waits on a full-clip decode | The GPU server is already running; do not load a second model in this child |
| Restoring the clipboard races the paste | Restore only after the paste keystroke; keep the delay short and covered by the clipboard seam test |
| Disabling Parakeet surprises a debug habit | Docs say the only happy path is whisper.cpp; the old modes are removed |

## Test plan

Seams:

- Router: `auto` stop uses the whisper.cpp transcriber on the wav and does not start `whisper-stream`
- Clipboard: save, paste, restore, including an empty prior clipboard
- Nix: the two retired units are absent from the built system; `whisper-cpp-asr` remains

- [x] Dictation unit tests pass
- [x] A stubbed transcriber proves the wav path and the clipboard round-trip without a microphone
- [x] `nix-instantiate` / flake eval shows the retired units gone

## Verification

- [x] Tests in the dictation package pass
- [x] Alejandra on touched Nix
- [x] README and `doc/dictation-ptt.md` updated
