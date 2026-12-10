# PLAN-68 — Refreshed llama-swap model list for 1x RTX 3090

- **Status**: ready (blocked by #67)
- **PRD**: [[../prd/PRD-65-local-llm-stack|PRD-65]]
- **Date**: 2026-12-10

## Summary

Replace the entries in `dev/llama-swap/config.yaml.template` with about 6 current models, each one loaded and measured on neo-nix.

## Constraints

| ADR | Constraint |
| --- | ---------- |
| [[../foam/decisions/ADR-009-reject-strata|ADR-009]] | llama.cpp only |

Hardware: one RTX 3090 24 GB, about 4.4 GB used by whisper-server and the desktop, 31 GB RAM, 16 threads. HF cache `/hdd/huggingface` (1.1 TB free).

## Slots

| Slot | Need |
| ---- | ---- |
| general + vision | best current instruct model with mmproj that fits |
| coding / agentic | best current coder with good tool calls |
| fast MoE | 30–35B-A3B class, auto-fit allowed |
| small fast | low latency, used by dictation cleanup and neomind |
| reasoning | optional, if a distinct model beats the others |
| embedding | keep `embeddinggemma:300m` unless a better small one exists |

Pick the newest releases as of 2026-12 (check unsloth / ggml-org GGUF repos, prefer UD-Q4_K_XL). Discard q8 variants that do not fit.

## Tasks

- [ ] Research candidates; note source URL and size
- [ ] For each: start the store `llama-server` on a spare port with the template flags, run the bench (TTFT, prefill t/s, decode t/s on a short prompt and a ~12k-token prompt), stop it. Record a table in this plan
- [ ] Update the template, `dev/opencode/opencode.json`
- [ ] Consumers: if `glm-4.7-flash:q4` is replaced, update `dev/ai.nix` (neomind), `scripts/ai/dictation-ptt/dictation_lexicon.py` + its test + README, `doc/dictation-ptt.md`
- [ ] List cached GGUF no longer referenced, with sizes, in the PR body (do not delete)
- [ ] `nixos-rebuild build --flake .#neo-nix`, dictation tests pass

## Results

(worker fills the bench table here)
