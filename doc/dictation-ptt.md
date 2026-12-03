# dictation-ptt

Local push-to-talk dictation on neo-nix.

## Behavior

- **Start** (`dictation-ptt start`): PipeWire records one microphone clip for the whole press. `auto` and `stream` do not start `whisper-stream`.
- **Stop** (`dictation-ptt stop`): send that WAV to the warm whisper.cpp server at `http://127.0.0.1:10311` (`/inference`), paste the transcript at focus (`wl-copy` + `Ctrl+Shift+V` via `wtype`), then restore the previous clipboard text. No cloud STT.
- **Happy path**: no desktop notifications. Mic failure, empty capture, missing paste tools, and transcriber failure still notify at critical urgency. An empty transcript does not notify and does not paste.

## Configuration

| Variable | Default | Meaning |
| -------- | ------- | ------- |
| `DICTATION_STT` | `auto` | `auto`, `stream`, and `whisper` transcribe the clip with whisper.cpp. Any other value notifies and does not paste |
| `DICTATION_WHISPER_URL` | `http://127.0.0.1:10311` | whisper.cpp server base URL (localhost only) |
| `DICTATION_STT_TIMEOUT` | `60` | HTTP timeout in seconds |

`wyoming-faster-whisper` and `parakeet-asr` are not enabled. `whisper-cpp-asr` stays on so the model remains warm.

Operator details: `scripts/ai/dictation-ptt/README.md`. Decision: [[foam/decisions/ADR-007-full-clip-dictation|ADR-007]].
