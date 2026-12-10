# dictation-ptt

Local dictation (hold or toggle): a press records one microphone clip with PipeWire. Release sends that file to the warm local whisper.cpp server, applies `lexicon.json`, asks llama-swap to clean the text, and pastes at focus (`Ctrl+Shift+V` via `wtype`), then puts the previous clipboard text back. No cloud STT, no `whisper-stream`, no live overlay. Audio is not sent to llama-swap.

WAV captures (for silence / max-duration watchers) go under `/tmp/dictation-ptt-$UID/` (not the small `XDG_RUNTIME_DIR` tmpfs) so long sessions cannot fill the session runtime.

## Configuration

Settings live in `~/.config/dictation-ptt/config.json` (override path with `DICTATION_CONFIG`). DMS **Dictation PTT** settings write this file and regenerate the niri bind fragment on save.

| Key | Default | Description |
|-----|---------|-------------|
| `mode` | `toggle` | `hold` or `toggle` — affects keyboard bind and Stream Deck fragment (install relaunches StreamController) |
| `keyboard_key` | `Pause` | Linux key for PTT (`Pause` default; avoid Moonlander special-layer ScrollLock). Daemon grabs+filters it. |
| `silence_enabled` | `true` | Auto-stop after quiet period while listening |
| `silence_ms` | `2500` | Quiet period (ms) before silence auto-stop |
| `max_duration_enabled` | `true` | Hard cap on listening length |
| `max_sec` | `180` | Max listening duration (seconds) |

Example:

```json
{
  "mode": "toggle",
  "keyboard_key": "Pause",
  "silence_enabled": true,
  "silence_ms": 2500,
  "max_duration_enabled": true,
  "max_sec": 180
}
```

Write from CLI (also syncs niri + Stream Deck and relaunches StreamController):

```bash
./scripts/ai/dictation-ptt/write-cli-config.sh toggle Pause true 2500 true 180
```

## Silence and max duration

While **listening**, background watchers (when enabled in config) can stop recording without a manual trigger:

| Watcher | Config | Behavior |
|---------|--------|----------|
| Silence | `silence_enabled`, `silence_ms` | Stops after `silence_ms` ms without speech (default 2.5 s) |
| Max duration | `max_duration_enabled`, `max_sec` | Forced stop after `max_sec` seconds (default 180 s) |

These are especially important in **hold** mode on the **keyboard**: niri cannot bind key release (see below), so silence and max duration are the primary keyboard stop paths besides DMS / CLI / Stream Deck.

Disable silence for manual-only stop: set `"silence_enabled": false` in config (or turn off in DMS settings).

## Triggers

### Stream Deck (mode-aware)

Versioned fragments under `scripts/ai/dictation-ptt/streamcontroller/`:

| Mode | Fragment | Behavior |
|------|----------|----------|
| `hold` | `stt-key.json` | Key Down → `start`, Key Up → `stop` (true press+release hold) |
| `toggle` | `stt-key-toggle.json` | Key Down → `toggle` (single RunCommand) |

**Hold assigner pattern:** `RunCommand` only *runs* on its “Key Down” assigner, but tracks a `registered_down` flag that must be cleared by a “Key Up” assigner — otherwise the action fires only once.

| Action | Physical Key Down | Physical Key Up |
|--------|-------------------|-----------------|
| Start | → Key Down (run start) | → Key Up (reset flag) |
| Stop | → Key Up (reset flag) | → Key Down (run stop) |

Install or restore the key at **1x0** (label **STT**) from config mode (or override):

```bash
./scripts/ai/dictation-ptt/streamcontroller/install-stt-key.sh
# explicit:
./scripts/ai/dictation-ptt/streamcontroller/install-stt-key.sh --mode hold
./scripts/ai/dictation-ptt/streamcontroller/install-stt-key.sh --mode toggle
# then restart StreamController
```

After editing `~/.var/app/com.core447.StreamController/data/pages/default.json` by hand, restart StreamController. Prefer the **Nix** StreamController binary (not Flatpak) so PATH sees `dictation-ptt`.

Also versioned: `default-page.snapshot.json` (hold layout reference), `install-stt-key.sh`.

### DMS bar widget (click toggle)

The **DictationPtt** plugin (`dictationPtt`) shows an always-on mic icon on the Dank Material Shell bar. Click toggles recording (start/stop). States: idle (`mic`), listening (`fiber_manual_record`, red), transcribing (`hourglass_top`, amber). Polls `dictation-ptt status --json` every 400 ms.

**DMS settings** (plugin settings panel):

- **Trigger mode** — `hold` or `toggle` (see semantics below; keyboard vs Stream Deck differ in hold mode)
- **Keyboard key** — niri XKB name; synced to `~/.config/niri/dms/dictation-ptt.kdl`
- **Silence auto-stop** / **Silence timeout (ms)**
- **Max duration** / **Max duration (seconds)**
- **Recovery** buttons: Force stop, Cancel, Clean, Reset, Restart backends
- **Write config now** — force persist + niri sync

Opening **Dictation PTT** settings bootstraps `~/.config/dictation-ptt/config.json` and regenerates the niri bind file.

### Keyboard (niri Scroll_Lock)

`desktop/niri/config.kdl` optionally includes `dms/dictation-ptt.kdl` (separate from DMS-owned `dms/binds.kdl` so regenerations do not wipe dictation binds). Saving DMS settings (or running the sync script) writes:

`~/.config/niri/dms/dictation-ptt.kdl`

| `config.json` `mode` | Bind behavior |
|----------------------|---------------|
| `hold` (default) | **Press** → `dictation-ptt start` only |
| `toggle` | **Press** → `dictation-ptt toggle` |

**niri key-release binds are not supported** on niri 25.x/26.04 (PR [niri-wm/niri#3621](https://github.com/niri-wm/niri/pull/3621) still open; `Key+Release` / `Scroll_Lock+Release` fails `niri validate`). In **hold** mode the keyboard therefore cannot stop on key-up. Stop via:

- silence auto-stop (`silence_enabled` / `silence_ms`, default 2500 ms), and/or
- max duration (`max_duration_enabled` / `max_sec`, default 180 s), and/or
- DMS widget click / recovery buttons / CLI / Stream Deck Key Up

True press+release hold remains available on the **Stream Deck** path above.

Default key in settings is `ScrollLock`; the sync script maps it to the XKB name **`Scroll_Lock`** (required by niri). Other keys must use valid XKB names (see `wev`).

Regenerate / reload:

```bash
# After editing ~/.config/dictation-ptt/config.json by hand:
./scripts/ai/dictation-ptt/sync-niri-bind.sh
# Prefer explicit reload (also attempted by the script):
niri msg action load-config-file
```

Validate the generated fragment:

```bash
niri validate -c ~/.config/niri/dms/dictation-ptt.kdl
```

## Recovery commands

Use when dictation is stuck (`listening` / `transcribing`), WAV cache is large, or orphaned processes remain.

| Command | Effect |
|---------|--------|
| `dictation-ptt force-stop` | Kill recording, watchers, in-flight transcribe; set state `idle` |
| `dictation-ptt cancel` | Alias of `force-stop` |
| `dictation-ptt clean` | Remove WAV files under data dir; clear pid files |
| `dictation-ptt reset` | `force-stop` + `clean` + ensure `idle` |

Same commands are exposed as buttons in DMS **Dictation PTT** settings. **Restart backends** restarts `whisper-cpp-asr` (system or user unit, best-effort).

Quick recovery when idle is wrong or RAM is climbing:

```bash
dictation-ptt status
dictation-ptt status --json
dictation-ptt reset
```

## Troubleshooting stuck state / RAM

Symptoms: bar icon stuck on listening/transcribing, repeated notifications, growing RAM, or large files under `/tmp/dictation-ptt-$UID/`.

1. Check state: `dictation-ptt status --json` (fields: `state`, `elapsed_ms`, `record_pid`, `wav_bytes`, `mode`).
2. **Reset**: `dictation-ptt reset` (preferred one-shot fix).
3. If processes remain: `dictation-ptt force-stop`, then inspect `pgrep -af 'pw-record|whisper_cpp_transcribe|openai_transcribe|wyoming_transcribe'`.
4. **Clean cache**: `dictation-ptt clean` or remove stale WAV under `/tmp/dictation-ptt-$UID/` (default `DICTATION_DATA_DIR`).
5. Reinstall Stream Deck key if hold/toggle behavior mismatches config: `install-stt-key.sh [--mode hold|toggle]`.
6. After config or niri changes: `sync-niri-bind.sh` and `niri msg action load-config-file`.
7. STT backend issues: restart `whisper-cpp-asr` (`systemctl restart whisper-cpp-asr`) or use DMS **Restart backends**.

State and lock files: `$XDG_RUNTIME_DIR/dictation-ptt/` (runtime). Audio cache: `/tmp/dictation-ptt-$UID/` by design — avoids filling the small session tmpfs.

## STT backends

| Backend | Port | Service | Role |
|---------|------|---------|------|
| **whisper.cpp** large-v3-turbo (CUDA) | `10311` | `whisper-cpp-asr` | **Only happy path** — POST the whole clip to `/inference` on release ([[foam/decisions/ADR-007-full-clip-dictation\|ADR-007]]) |

`auto`, `stream`, and `whisper` all use that server (`DICTATION_WHISPER_URL`, default `http://127.0.0.1:10311`). Any other `DICTATION_STT` value notifies and does not paste. `whisper-stream` is not started. `wyoming-faster-whisper` and `parakeet-asr` are not enabled.

The listener is localhost-only. No cloud STT. Timeout: `DICTATION_STT_TIMEOUT` (default 60 seconds).

## Lexicon and cleanup

File: `~/.config/dictation-ptt/lexicon.json` (override with `DICTATION_LEXICON`). A missing file or `{}` leaves the transcript unchanged and sends no extra whisper hint. Invalid JSON shows one critical notice and is ignored; the paste still happens.

```json
{
  "words": ["NixOS", "Graphify"],
  "replacements": [{"from": "graphifa", "to": "Graphify"}]
}
```

`words` are sent as the whisper.cpp initial `prompt`, joined in file order with `", "`. `replacements` run on the transcript before cleanup: whole word, case-insensitive match on `from`, `to` written exactly. A longer `from` is applied before a shorter one so a phrase is not split into words.

Cleanup is `POST` `DICTATION_LLM_URL` (default `http://127.0.0.1:9292/v1/chat/completions`) with model `DICTATION_LLM_MODEL` (default `nemotron-3.5-bolt:e4b-q4`). The JSON body contains the replaced transcript and the lexicon spellings. It asks the model to fix punctuation, capitalization, fillers, and obvious recognition errors without paraphrasing, reordering, or adding. Timeout is 20 seconds. The bearer is `LLAMA_SWAP_API_KEY` when set, otherwise the agenix EnvironmentFile `/run/agenix/llama-swap-api-key`. That value is never logged.

Failure paste: if cleanup times out, returns a non-200 (including 401), or returns an empty message, dictation pastes the lexicon-corrected transcript and raises one critical notice.

## Latency expectations

While the key is held, only the WAV grows. Release waits on one decode of that file by the GPU server that is already running. Paste uses `Ctrl+Shift+V`, then the clipboard text from before the paste is written back.

| Phase | What happens |
|-------|----------------|
| While held | PipeWire WAV only |
| On release | whisper.cpp `/inference` (lexicon `words` as prompt), exact replacements, llama-swap cleanup (20s cap), paste, clipboard restore |

## Notifications

Happy-path start / stop / toggle / recovery emit **no** desktop toast — the DMS DictationPtt widget is the status surface.

Critical notifications only (title **Dictation**, replace-id to avoid stacking):

| Event | Body | Urgency |
|-------|------|---------|
| Error | mic / lock / empty capture / missing paste tools / STT failure / invalid lexicon / cleanup failure | critical |

Empty transcripts do not notify and do not paste.

## CLI

```bash
dictation-ptt start         # begin recording
dictation-ptt stop          # stop, transcribe, paste
dictation-ptt toggle        # start or stop (DMS widget / toggle mode)
dictation-ptt status        # idle | listening | transcribing
dictation-ptt status --json # machine-readable status
dictation-ptt force-stop    # kill session, return idle
dictation-ptt cancel        # alias force-stop
dictation-ptt clean         # remove WAV cache
dictation-ptt reset         # force-stop + clean
```

## Manual test

```bash
dictation-ptt start
# speak
dictation-ptt stop
```

`DICTATION_STT=whisper` is the same path as `auto`.

Automated checks (from repo):

```bash
bash scripts/ai/dictation-ptt/test_recovery.sh
bash scripts/ai/dictation-ptt/test_watchers.sh
bash scripts/ai/dictation-ptt/test_dictation_state.sh
bash scripts/ai/dictation-ptt/test_streaming_stt.sh
bash scripts/ai/dictation-ptt/test_paste_once.sh
```

Lexicon and cleanup (from `scripts/ai/dictation-ptt`, needs `pytest` and `httpx`):

```bash
python3 -m pytest -q test_dictation_lexicon.py
```

## Failures

Critical desktop notifications titled **Dictation** appear for mic/PipeWire issues, lock conflicts, empty capture, missing paste tools (`wl-copy`, `wtype`), STT/model errors, invalid lexicon JSON, and cleanup failure. On cleanup failure the lexicon-corrected transcript is still pasted. Success paths stay silent.
