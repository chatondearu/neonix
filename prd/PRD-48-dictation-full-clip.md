# PRD-48 — Full-clip dictation with lexicon and local cleanup

- **Status**: approved
- **GitHub**: [#48](https://github.com/chatondearu/neonix/issues/48)
- **Date**: 2026-12-03
- **Tags**: #product #stt

## Problem

Push-to-talk decodes with `whisper-stream` and a small model while the key is held. The pasted text loses the end of the sentence, repeats or drops a window, and has no memory of the words this person actually uses. Desktop dictation apps that work (VoiceInk, Handy, Superwhisper) record the utterance, transcribe it once, apply an explicit word list, then optionally clean the text.

## Goals

- [ ] A press records one microphone clip and release pastes a transcript at focus
- [ ] Transcription uses the warm local whisper.cpp GPU server on the whole clip
- [ ] A local lexicon fixes known words exactly and hints the recognizer
- [ ] A local LLM cleans punctuation and recognition artifacts without paraphrasing
- [ ] If that LLM fails, the lexicon-corrected transcript still pastes
- [ ] The previous clipboard contents come back after the paste
- [ ] Happy-path toasts stay off; failures still notify
- [ ] Existing triggers (`start` / `stop` / `toggle`, Stream Deck, keyboard) stay

## Non-goals

- Meeting capture, system audio, speaker labels, summaries
- Cloud speech-to-text
- Voice activity detection before decode
- Fuzzy word matching
- Calling neomind on the paste path
- Text-to-speech
- Changing the paste chord (`Ctrl+Shift+V`)
- A learned dictionary that updates itself from edits

## Users & scenarios

| Persona | Scenario |
| ------- | -------- |
| Workstation owner | Holds the dictation key, speaks French, releases; the sentence appears at the cursor |
| Workstation owner | Says a name the model usually mangles; the lexicon spelling is what gets pasted |
| Workstation owner | llama-swap is down; the raw transcript (after lexicon replacements) still pastes, with one critical notice |
| Workstation owner | The clipboard held a previous copy; after paste it holds that copy again |

## Requirements

### Functional

- [ ] `auto` and `stream` record with PipeWire and do not start `whisper-stream`
- [ ] Release sends the clip to whisper.cpp at `127.0.0.1:10311` and pastes the result
- [ ] Lexicon path is `~/.config/dictation-ptt/lexicon.json`, overridable with `DICTATION_LEXICON`
- [ ] `words` are sent as the recognizer hint; `replacements` are exact whole-word substitutions applied before cleanup
- [ ] Cleanup is one chat completion to llama-swap at `127.0.0.1:9292` with the bearer from the existing credential, text only, lexicon included, no paraphrase
- [ ] Cleanup failure (timeout, HTTP error, empty body) pastes the lexicon text and notifies once at critical urgency
- [ ] Paste saves and restores the clipboard
- [ ] `wyoming-faster-whisper` and `parakeet-asr` are not enabled
- [ ] The bearer token is never written to logs or notices

### Non-functional

- [ ] Audio and the cleanup request stay on localhost
- [ ] A missing or empty lexicon does not change transcription
- [ ] Invalid lexicon JSON notifies and is ignored; dictation still pastes
- [ ] One child = one PR; Conventional Commits; English artifacts
- [ ] Format Nix with alejandra when a `.nix` file changes

## Related project memory

- ADRs: [[../foam/decisions/ADR-007-full-clip-dictation|ADR-007]] supersedes the [[../foam/decisions/ADR-006-ptt-streaming-whisper-stream|ADR-006]] happy path. [[../foam/decisions/ADR-001-llama-swap-lan-auth|ADR-001]] still requires llama-swap authentication.
- Previous product: [[PRD-29-dictation-ptt-quiet-streaming|PRD-29]] notification and trigger rules still hold. Its streaming-while-held goal does not.
- Neomind voice channel is future work in that repo (ADR-012). This PRD only leaves the lexicon file as the seam.

## Open questions

None. Owner GO on 2026-12-03 accepted the pipeline: full clip, whisper.cpp, lexicon, llama-swap cleanup, paste, clipboard restore.

## Success metrics

- A spoken French sentence is pasted at focus after release
- A lexicon `from` value in the transcript is the `to` value in the paste, including when cleanup ran
- With llama-swap stopped, release still pastes and shows one critical notice
- `auto` does not launch `whisper-stream`
- After a rebuild, Wyoming faster-whisper and Parakeet are not running

## Implementation pointer

- [[../plans/PLAN-49-full-clip-whisper|PLAN-49]] — clip transcription and paste (#49)
- [[../plans/PLAN-50-lexicon-llm|PLAN-50]] — lexicon and cleanup (#50), blocked by #49
