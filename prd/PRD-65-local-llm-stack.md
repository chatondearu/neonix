# PRD-65 — Local LLM stack: review, model refresh, gaming mode

- **Status**: approved
- **Date**: 2026-12-10
- **Tags**: #product #ai
- **GitHub**: epic [#65](https://github.com/chatondearu/neonix/issues/65), children #66 #67 #68 #69

## Problem

The local LLM stack (llama-swap in front of llama.cpp CUDA) has drifted. Some entries no longer load on the single RTX 3090 (`qwen3.5:35b-a3b-q4` OOMs because `--n-gpu-layers 999` disables auto-fit while whisper-server holds about 2 GB). A dead `dev/llama-swap/config.yaml` sits beside the real template. The model list predates recent releases. Games have to compete with resident LLM and STT VRAM, and there is no one-step way to free it.

## Goals

- [ ] Strata evaluation recorded and rejected ([[../foam/decisions/ADR-009-reject-strata|ADR-009]]) — #66
- [ ] Review findings fixed in `dev/ai-llama.nix`, the llama-swap template and `pkgs/llama-*` — #67
- [ ] About 6 llama-swap entries, each one loaded and measured on neo-nix — #68
- [ ] `ai-gaming on|off|status` frees VRAM, also triggered by GameMode start/end — #69

## Non-goals

- Strata or any second inference engine
- Deleting cached GGUF files (list them for the user instead)
- Changing the LAN exposure / auth model ([[../foam/decisions/ADR-001-llama-swap-lan-auth|ADR-001]])
- A desktop-shell toggle widget

## Users & scenarios

| Persona | Scenario |
| ------- | -------- |
| Operator | Launches a Steam game with `gamemoderun %command%`; llama-swap and whisper stop, VRAM is free; they come back when the game exits |
| Operator | Runs `ai-gaming on` before a game without GameMode, `ai-gaming off` after |
| opencode / neomind / dictation | Call llama-swap with a model name that exists and loads |

## Requirements

### Functional

- [ ] Every llama-swap entry loads on 1x RTX 3090 with whisper-server resident
- [ ] Model names used by consumers keep working: `dev/ai.nix` (neomind), `scripts/ai/dictation-ptt` (+ tests, README, `doc/dictation-ptt.md`), `dev/opencode/opencode.json`
- [ ] `ai-gaming on` stops `llama-swap.service` and `whisper-cpp-asr.service` without a password prompt; `off` starts them; `status` shows state and VRAM used
- [ ] GameMode `end` restores only what GameMode `start` stopped (a manual `on` survives a game exit)

### Non-functional

- [ ] Polkit grant limited to start/stop of those two units, for the `chaton` user only
- [ ] `nixos-rebuild build --flake .#neo-nix` passes; `alejandra` clean

## Related project memory

- ADRs: [[../foam/decisions/ADR-001-llama-swap-lan-auth|ADR-001]], [[../foam/decisions/ADR-009-reject-strata|ADR-009]]

## Open questions

- None. While gaming mode is on, neomind and dictation cleanup fail fast (llama-swap down). Accepted.
