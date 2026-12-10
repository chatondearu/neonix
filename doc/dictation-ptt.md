# dictation-ptt

Local push-to-talk dictation on neo-nix.

## Behavior

- **Start** (`dictation-ptt start`): PipeWire records one microphone clip for the whole press. `auto` and `stream` do not start `whisper-stream`.
- **Stop** (`dictation-ptt stop`): send that WAV to the warm whisper.cpp server at `http://127.0.0.1:10311` (`/inference`), apply the lexicon, ask llama-swap to clean the text, paste at focus (`wl-copy` + `Ctrl+Shift+V` via `wtype`), then restore the previous clipboard text. No cloud STT. Audio stays on the whisper.cpp request.
- **Happy path**: no desktop notifications. Mic failure, empty capture, missing paste tools, and transcriber failure still notify at critical urgency. An empty transcript does not notify and does not paste. If cleanup fails, the lexicon-corrected transcript is pasted and one critical notice is shown.

## Configuration

| Variable | Default | Meaning |
| -------- | ------- | ------- |
| `DICTATION_STT` | `auto` | `auto`, `stream`, and `whisper` transcribe the clip with whisper.cpp. Any other value notifies and does not paste |
| `DICTATION_WHISPER_URL` | `http://127.0.0.1:10311` | whisper.cpp server base URL (localhost only) |
| `DICTATION_STT_TIMEOUT` | `60` | whisper.cpp HTTP timeout in seconds |
| `DICTATION_LEXICON` | `~/.config/dictation-ptt/lexicon.json` | Lexicon JSON. Missing file or `{}`: no hints, no replacements |
| `DICTATION_LLM_URL` | `http://127.0.0.1:9292/v1/chat/completions` | llama-swap chat completion (text only) |
| `DICTATION_LLM_MODEL` | `nemotron-3.5-bolt:e4b-q4` | Model name sent to llama-swap |

Lexicon schema:

```json
{
  "words": ["NixOS", "Graphify"],
  "replacements": [{"from": "graphifa", "to": "Graphify"}]
}
```

`words` are joined, in file order, into the whisper.cpp `prompt` field. `replacements` are whole-word and case-insensitive; longer `from` phrases are applied before shorter ones; `to` is written exactly. Invalid JSON shows one critical notice and is ignored. Dictation still pastes.

Cleanup is one `POST` with a 20s timeout. The body is the replaced transcript plus the lexicon spellings. It must not paraphrase. The bearer is `LLAMA_SWAP_API_KEY`, or the agenix file `/run/agenix/llama-swap-api-key` when that variable is unset. The bearer is not logged. On timeout, non-200 (including 401), or an empty message, failure paste uses the lexicon-corrected transcript and raises one critical notice.

`wyoming-faster-whisper` and `parakeet-asr` are not enabled. `whisper-cpp-asr` stays on so the model remains warm.

Operator details: `scripts/ai/dictation-ptt/README.md`. Decision: [[foam/decisions/ADR-007-full-clip-dictation|ADR-007]].
