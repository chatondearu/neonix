---
title: "fix(ai): llama-swap and llama.cpp review fixes"
status: in-progress
priority: P2
updated: 2026-12-10
github_issue: 67

---

## Goal

Every existing llama-swap entry loads on 1x 3090 next to whisper; dead and stale config gone.

## Acceptance

- [ ] No entry forces `--n-gpu-layers 999` when it does not fit
- [ ] `dev/llama-swap/config.yaml` removed
- [ ] Review findings fixed or listed in the PR
- [ ] `nixos-rebuild build --flake .#neo-nix` passes
