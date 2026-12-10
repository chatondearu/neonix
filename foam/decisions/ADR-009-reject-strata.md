# ADR-009 — Keep llama-swap + llama.cpp, reject Strata

- **Status**: accepted
- **Date**: 2026-12-10
- **Tags**: #ai #architecture
- **GitHub**: [#66](https://github.com/chatondearu/neonix/issues/66) (child of [#65](https://github.com/chatondearu/neonix/issues/65))

## Context

[Strata](https://github.com/Niko1221/Strata) (MIT, built on llama.cpp/ggml) is a local inference engine for large MoE models on consumer GPUs. It keeps attention, routers and hot experts in VRAM, runs cold experts from RAM, and adds MTP speculative decoding and cross-turn KV reuse. It exposes OpenAI and Anthropic APIs.

neo-nix has one RTX 3090 (24 GB, about 4.4 GB already used by whisper-server and the desktop) and 31 GB RAM. The local stack is llama-swap (model router, ADR-001 auth) in front of a nixpkgs CUDA build of llama.cpp.

Benchmark on 2026-12-10: same file `unsloth/Qwen3.5-35B-A3B-GGUF:UD-Q4_K_XL` (20.7 GB), 16k context, temperature 0, thinking off, one run per prompt. Strata 0.2.29 (engine 0.1.73 cuda13, `--tune skip`, int8 KV, MTP drafting) vs llama.cpp b9190 (`--flash-attn on`, q8_0 KV, auto-fit).

| Prompt | Strata decode | llama.cpp decode | Strata prefill | llama.cpp prefill |
| ------ | ------------- | ---------------- | -------------- | ----------------- |
| short code (48 tok in) | 77 t/s | 64 t/s | — | — |
| French prose (35 tok in) | 67 t/s | 50 t/s | — | — |
| long context (13,755 tok in) | 57 t/s | 64 t/s | 2041 t/s (6.7 s) | 1113 t/s (12.4 s) |

On the long-context lookup, Strata answered correctly and llama.cpp did not. That is a single sample, not a quality verdict.

The llama-swap entry `qwen3.5:35b-a3b-q4` did not load at all: `--n-gpu-layers 999` disables llama.cpp auto-fit, and 20.7 GB plus the resident 4.4 GB is more than 24 GB (OOM). llama.cpp numbers above are with that flag removed.

## Decision

Keep llama-swap + llama.cpp as the only local inference stack. Do not install Strata on neo-nix.

## Alternatives considered

| Alternative | Why rejected |
| ----------- | ------------ |
| Replace llama-swap with Strata | Supports only 4–5 model families (Qwen 35B-A3B, Qwen3.8-Flash-Next, Hy4-Flash, Inkling); no multi-model swapping; its headline models need 64–128 GB RAM (neo-nix has 31 GB) |
| Strata as one llama-swap backend for Qwen 35B-A3B | +20 % decode / ×1.8 prefill on one model does not pay for packaging a self-updating, signed-feed binary engine outside nixpkgs (against the pin model of ADR-005/ADR-008) |
| Install from the upstream script in `$HOME` | Unmanaged binaries; young project (0.2.x) whose defaults change between releases |

## Consequences

- **Positive**: one reproducible, pinned stack; any GGUF architecture llama.cpp supports.
- **Negative**: llama.cpp leaves about 20 % decode and half the long-prompt prefill on the table for MoE models that overflow VRAM. Partly recoverable with `--n-cpu-moe` / auto-fit tuning.
- **Constraint**: llama-swap entries must not force `--n-gpu-layers 999` for models that do not fit next to whisper-server (fixed in [#67](https://github.com/chatondearu/neonix/issues/67)).

Revisit when RAM is 64 GB or more, when a 100B+ MoE becomes the daily model, or when Strata lands in nixpkgs.

## Notes

- On NixOS the Strata engine needs `LD_LIBRARY_PATH=/run/opengl-driver/lib`, otherwise it reports "CUDA driver version is insufficient" even with driver 595 / CUDA 13.2.
- Strata writes to `~/.local/share/strata`, `~/.local/state/strata` and `~/.config/strata` even with `STRATA_DATA_DIR` set. All three were removed after the test.

## References

- Epic [[../../prd/PRD-65-local-llm-stack|PRD-65]]
- [[ADR-001-llama-swap-lan-auth|ADR-001]]
- `dev/ai-llama.nix`, `dev/llama-swap/config.yaml.template`
