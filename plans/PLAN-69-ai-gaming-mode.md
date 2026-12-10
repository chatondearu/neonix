# PLAN-69 — ai-gaming mode

- **Status**: ready
- **PRD**: [[../prd/PRD-65-local-llm-stack|PRD-65]]
- **Date**: 2026-12-10

## Summary

`ai-gaming on|off|status` stops and restarts `llama-swap.service` and `whisper-cpp-asr.service` to free VRAM. GameMode start/end hooks call it automatically.

## Constraints

| ADR | Constraint |
| --- | ---------- |
| [[../foam/decisions/ADR-001-llama-swap-lan-auth|ADR-001]] | Do not touch auth or exposure |

## Technical approach

- New module `dev/ai-gaming.nix`, imported from `dev/default.nix` (do not edit `dev/ai-llama.nix`: #67 owns it).
- `pkgs.writeShellApplication` `ai-gaming`:
  - `on [--auto]`: `systemctl stop` both units, write a state file under `$XDG_RUNTIME_DIR` with the source (`manual` / `auto`), print VRAM used (`nvidia-smi`).
  - `off [--auto]`: with `--auto`, restore only when the state source is `auto`; start both units; remove the state file.
  - `status`: units active state, state file, VRAM used.
- `security.polkit.extraConfig`: allow `org.freedesktop.systemd1.manage-units` for user `chaton` when `action.lookup("unit")` is one of the two units and `verb` is `start`/`stop`/`restart`.
- `programs.gamemode.settings.custom.start = "ai-gaming on --auto"`, `end = "ai-gaming off --auto"` (merge with `gaming/default.nix`, which only sets `enable`).
- Only enable units that exist: guard with `config.neo.ai.llama.enable`.

## Tasks

- [ ] Module + script + polkit + gamemode hooks
- [ ] One bash self-check of the state logic (manual `on` survives `off --auto`) runnable without systemd (e.g. a `DRY_RUN=1` mode)
- [ ] `nixos-rebuild build --flake .#neo-nix`, `alejandra --check`
- [ ] Short section in `AGENTS.md` AI Tool: how to use `ai-gaming`

## Verify

Build only in agent sessions. Live check after the user switches: `ai-gaming on && nvidia-smi`, `ai-gaming off`.
