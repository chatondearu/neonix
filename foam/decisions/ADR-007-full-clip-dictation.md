# ADR-007 — Full-clip dictation, then text correction

- **Status**: accepted
- **Date**: 2026-12-03
- **Tags**: #stt #ai #dictation
- **GitHub**: [#48](https://github.com/chatondearu/neonix/issues/48)

## Context

[[ADR-006-ptt-streaming-whisper-stream|ADR-006]] made `whisper-stream` (`ggml-small`) the push-to-talk happy path: decode while the key is held, stitch sliding windows, kill the process on release. That path cuts the tail of the utterance, drops or repeats a window, and runs a small model. The owner asked for a dictation system that finally works, shaped like VoiceInk and the other desktop dictation apps (one clip, one transcription, then a text cleanup), and that can later be called by neomind without putting neomind on the paste path.

Owner GO on 2026-12-03.

## Decision

1. **Capture.** `auto` and `stream` record one microphone clip with PipeWire for the whole press. They do not start `whisper-stream`.
2. **Transcribe.** On release, send that whole clip to the already-running local whisper.cpp GPU server (`large-v3-turbo` on `127.0.0.1:10311`). No cloud speech API.
3. **Lexicon.** `~/.config/dictation-ptt/lexicon.json` (override `DICTATION_LEXICON`) holds `words` (short hints passed with the audio) and `replacements` (exact `from` → `to` after the transcript). A missing file is an empty lexicon. Matching is whole-word and case-insensitive; `to` is written as given. No fuzzy match.
4. **Cleanup.** After replacements, send the **text only** to llama-swap (`127.0.0.1:9292`) with the lexicon in the prompt. The model fixes punctuation, fillers, and obvious recognition artifacts. It must not paraphrase, reorder, or add content. Authenticate with the existing llama-swap credential ([[ADR-001-llama-swap-lan-auth|ADR-001]]). Never log the bearer.
5. **Failure.** If cleanup times out, is unauthorized, or returns nothing, paste the lexicon-corrected transcript and raise one critical notice.
6. **Paste.** Paste at focus with the existing chord. Restore the clipboard from before the paste.
7. **Services.** Do not enable `wyoming-faster-whisper` or `parakeet-asr`. Leave `whisper-cpp-asr` running so the model stays warm.
8. **Neomind.** Dictation does not call neomind. The lexicon file is the later seam.

## Alternatives considered

| Alternative | Why rejected |
| ----------- | ------------ |
| Keep the ADR-006 `whisper-stream` happy path | The accepted quality ceiling (cut tail, stitch errors, small model) is the bug |
| Meetily-style meeting capture (system audio, diarization, summary) | Different product; ruled out for this workstation dictation |
| Voice activity detection on by default before decode | VoiceInk #853: default VAD dropped almost all of a long dictation |
| Cloud transcription (Wispr Flow, Aqua Voice) | Audio must stay on the machine |
| Fuzzy lexicon matching | Rewrites ordinary words that merely sound close |
| Call neomind during paste | The voice channel does not exist yet; a daemon hop would block dictation |

## Consequences

- **Positive**: one warm large model sees the whole utterance; known words survive; neomind can edit the same lexicon later.
- **Negative**: release latency includes a full-clip decode plus one local LLM call. A cold or slow LLM delays the paste until the timeout, then the uncleaned transcript is pasted.
- **Constraint**: stay on localhost. Do not put audio on the llama-swap request. Do not reintroduce `whisper-stream` as the `auto` path without a superseding ADR. Do not enable Wyoming faster-whisper or Parakeet as always-on services.

## References

- Supersedes the happy path of [[ADR-006-ptt-streaming-whisper-stream|ADR-006]]
- Amends the streaming-while-held goal of [[../../prd/PRD-29-dictation-ptt-quiet-streaming|PRD-29]]
- [[../../prd/PRD-48-dictation-full-clip|PRD-48]]
- [[ADR-001-llama-swap-lan-auth|ADR-001]]
