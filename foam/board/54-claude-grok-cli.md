---
title: "feat(ai): pin Claude Code and Grok Build CLIs"
status: in-progress
priority: P0
updated: 2026-12-10
---

## Goal

Ship `claude` and unified Grok Build `grok` (aliases `agent`, `cursor-agent`) on neo-nix PATH from pinned store packages; drop nixpkgs `cursor-cli`.

## Acceptance

- [ ] `claude --version` and `grok --version` (2.x) after switch
- [ ] `which cursor-agent` is the flake package, not nixpkgs `cursor-cli`
- [ ] Bump path is `pkgs/*/update.sh` then rebuild (no `curl | bash`)
