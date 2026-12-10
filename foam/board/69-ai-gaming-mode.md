---
title: "feat(ai): ai-gaming mode stops llama-swap and whisper to free VRAM"
status: in-progress
priority: P2
updated: 2026-12-10
github_issue: 69

---

## Goal

One command, and GameMode hooks, free the GPU for games and restore AI services after.

## Acceptance

- [ ] `ai-gaming on|off|status` works without sudo
- [ ] GameMode start/end call it; end restores only an auto start
- [ ] Polkit grant limited to the two units
