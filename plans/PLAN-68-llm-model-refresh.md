# PLAN-68 — Refreshed llama-swap model list for 1x RTX 3090

- **Status**: in-review (stacked on #67)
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

- [x] Research candidates; note source URL and size
- [x] For each: start the store `llama-server` on a spare port with the template flags, run the bench (TTFT, prefill t/s, decode t/s on a short prompt and a ~12k-token prompt), stop it. Record a table in this plan
- [x] Update the template, `dev/opencode/opencode.json`
- [x] Consumers: if `glm-4.7-flash:q4` is replaced, update `dev/ai.nix` (neomind), `scripts/ai/dictation-ptt/dictation_lexicon.py` + its test + README, `doc/dictation-ptt.md`
- [x] List cached GGUF no longer referenced, with sizes, in the PR body (do not delete)
- [x] `nixos-rebuild build --flake .#neo-nix`, dictation tests pass

## Results

Benched 2026-12-10 on neo-nix with the store `llama-server` b9190 on port 8812, whisper-server resident (~4.2 GB VRAM before load), template flags, temperature 0, `ignore_eos`, 300 tokens out. Short prompt = 42–85 tokens; long prompt = ~16.2k tokens (same text, tokenizers differ). TTFT = server `prompt_ms`. VRAM = whole GPU after the long run.

| Entry | Source (UD-Q4_K_XL) | GGUF | VRAM total | TTFT short / long | Prefill t/s short / long | Decode t/s short / long |
| ----- | ------------------- | ---- | ---------- | ----------------- | ------------------------ | ----------------------- |
| `gemma-4:26b-a4b-q4` (general + vision) | [unsloth/gemma-4-26B-A4B-it-GGUF](https://huggingface.co/unsloth/gemma-4-26B-A4B-it-GGUF) + mmproj, `--fit-target 2048` | 17.0 GB | 23.0 GiB | 0.05 s / 4.9 s | 940 / 3333 | 110.7 / 95.2 |
| `qwen3.8:27b-q4` (coding / agentic) | [unsloth/Qwen3.8-27B-GGUF](https://huggingface.co/unsloth/Qwen3.8-27B-GGUF), `--no-mmproj --parallel 1 --ctx-size 16384` | 17.7 GB | 22.1 GiB | 0.16 s / 12.9 s | 524 / 1259 | 38.0 / 35.8 |
| `qwen3.6:35b-a3b-q4` (fast MoE + vision) | [unsloth/Qwen3.6-35B-A3B-GGUF](https://huggingface.co/unsloth/Qwen3.6-35B-A3B-GGUF) + mmproj, `--fit-target 2048` | 22.4 GB | 22.4 GiB (experts spill to RAM) | 0.32 s / 17.3 s | 134 / 938 | 57.8 / 55.2 |
| `nemotron-3.5-bolt:e4b-q4` (small fast) | [unsloth/NVIDIA-Nemotron-3.5-Bolt-E4B-GGUF](https://huggingface.co/unsloth/NVIDIA-Nemotron-3.5-Bolt-E4B-GGUF), `--no-mmproj --reasoning off` | 5.1 GB | 8.5 GiB | 0.14 s / 2.9 s | 300 / 5563 | 119.4 / 99.5 |
| `embeddinggemma:300m` | unchanged (`embeddinggemma-2` needs a newer llama.cpp) | — | — | — | — | — |

Table above: model alone (Qwen3.8 at 32k ctx, Gemma at the default fit margin). With `embeddinggemma:300m` resident (its persistent group loads it beside every chat model), started first on another port with template flags, then the model, the same bench, then one `/v1/embeddings` call (HTTP 200 in every row):

| Entry (final flags) | VRAM total | TTFT short / long | Prefill t/s short / long | Decode t/s short / long |
| ------------------- | ---------- | ----------------- | ------------------------ | ----------------------- |
| `gemma-4:26b-a4b-q4` (`--fit-target 2048`) | 22.9 GiB | 0.08 s / 6.2 s | 584 / 2606 | 77.1 / 71.1 |
| `qwen3.8:27b-q4` (16k ctx) | 22.2 GiB | 0.23 s / 12.8 s | 369 / 1265 | 38.6 / 36.3 |
| `qwen3.6:35b-a3b-q4` (`--fit-target 2048`) | 22.5 GiB | 1.04 s / 19.3 s | 41 / 836 | 42.3 / 50.4 |

Failed co-loaded, then fixed: Gemma at the default margin died at load (mmproj `cudaMalloc` of 1.1 GiB after fit); Qwen3.8 at 32k ctx spilled to CPU (14.3 / 13.2 t/s, 84 s long TTFT). At 16k the ~16.2k-token long prompt fills the context, so it produced 168 tokens instead of 300.

Reference, old `glm-4.7-flash:q4` with the same bench: 22.0 GiB, TTFT 0.49 s / 5.0 s (10.4k), decode 103.5 / 100.9.

Dictation cleanup with the real `cleanup_transcript` prompt, 3 FR/EN samples: Bolt 0.18–0.39 s per call, GLM-4.7-Flash 10.5–32 s (it thinks; 32 s is past the 20 s dictation timeout). Bolt output kept the wording and removed fillers. It replaces GLM in dictation and neomind.

Tried and rejected:

- `qwen3.8:27b-q4` with mmproj and the default 4 slots: auto-fit spills layers to CPU, 13.8 t/s decode, 83 s TTFT on the long prompt.
- `qwen3.6:35b-a3b-q4` with the default fit margin (1 GiB): CUDA OOM on the long prompt. Auto-fit does not count the mmproj.
- NVIDIA-Nemotron-3.5-Lightning-30B-A3B (reasoning slot): b9190 fails with `wrong number of tensors; expected 417, got 408`. It needs a newer llama.cpp. The optional reasoning slot stays empty; Qwen3.8 and Qwen3.6 think by default.
- Architecture not in b9190: Qwen4-35B-A3B (`qwen4exp`), Inkling-2-Mini, embeddinggemma-2, North-Mini-Code-1.0 (`cohere2moe`), Muse-Glimmer-30B, flint-v1.1.
- Too large for one 3090: Qwen3.8-Flash-Next (111 GB), GLM-5.3-Flash, Laguna-S-2.1, MiniMax-M3.1-Flash.
