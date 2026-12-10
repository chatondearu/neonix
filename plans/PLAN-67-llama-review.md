# PLAN-67 — llama-swap and llama.cpp review fixes

- **Status**: ready
- **PRD**: [[../prd/PRD-65-local-llm-stack|PRD-65]]
- **Date**: 2026-12-10

## Summary

Full review of the local LLM stack, then the smallest fixes. Model names stay the same (renames belong to #68).

## Constraints (from ADRs)

| ADR | Constraint |
| --- | ---------- |
| [[../foam/decisions/ADR-001-llama-swap-lan-auth|ADR-001]] | Keep `0.0.0.0:9292` + `apiKeys`; do not weaken auth |
| [[../foam/decisions/ADR-009-reject-strata|ADR-009]] | llama.cpp only; no forced `--n-gpu-layers 999` for models that do not fit next to whisper |

## Scope

Files: `dev/ai-llama.nix`, `dev/llama-swap/config.yaml.template`, `dev/llama-swap/config.yaml` (delete), `pkgs/llama-cpp/*`, `pkgs/llama-swap/*`.

Known findings to fix:

- `dev/llama-swap/config.yaml` (489 lines) is not referenced anywhere; delete it.
- `--n-gpu-layers 999` disables llama.cpp auto-fit; `qwen3.5:35b-a3b-q4` OOMs (20.7 GB + about 4.4 GB resident). Drop the flag where the model does not fit fully; let fit place MoE experts (or set `--n-cpu-moe`).
- Check the rest: llama-swap pin (280) vs upstream latest, llama.cpp build (nixpkgs b9190, sm_86), unit hardening, `healthCheckTimeout: 28800`, `ttl`, `--threads` vs 16 cores, embedding group, `--alias` duplicates, models with no `--jinja`.

## Tasks

- [ ] Review and list findings in the PR body (fixed / left with reason)
- [ ] Fix them in the files above
- [ ] Load-test each fixed entry directly with the store `llama-server` on a spare port (`LD_LIBRARY_PATH=/run/opengl-driver/lib`), stop it after
- [ ] `nixos-rebuild build --flake .#neo-nix` and `alejandra --check` on touched files

## Verify

No sudo in agent sessions: build only; the user runs `sudo nixos-rebuild switch --flake .#neo-nix`.
