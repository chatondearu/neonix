# PRD-54 — Claude Code and Grok Build CLIs on neo-nix

- **Status**: approved
- **Date**: 2026-12-10
- **Tags**: #product #ai #deployment

## Problem

neo-nix has no `claude` on PATH. The Grok Build unified CLI (`grok`, formerly Cursor `cursor-agent`) is also missing. A stale nixpkgs `cursor-cli` still owns `cursor-agent` and shadows a newer user copy under `~/.local/bin`.

## Goals

- [ ] `claude` on PATH from a pinned native binary
- [ ] Unified Grok Build CLI on PATH as `grok`, `agent`, and `cursor-agent` (version 2.x)
- [ ] nixpkgs `cursor-cli` removed from the system closure
- [ ] Updates via `pkgs/*/update.sh` (same light-pin path as `agy`), never `curl | bash`

## Non-goals

- Grok Build / Cursor desktop (already pinned as `pkgs/cursor`)
- Extra MCP servers, `settings.json`, or auto-login
- Deleting `~/.local/share/cursor-agent` or rewriting user shell rc
- Shipping `gork` as a fourth alias

## Users & scenarios

| Persona | Scenario |
| ------- | -------- |
| Operator | After switch, runs `claude` / `grok` once to log in interactively |
| orch.sh | Finds `claude` and `cursor-agent`/`agent` on PATH |

## Requirements

### Functional

- [ ] System packages provide `claude`, `grok`, `agent`, `cursor-agent`
- [ ] Auto-update of store binaries is disabled; bump the pin instead
- [ ] Kit skills keep linking into `~/.claude/skills` (existing maid)

### Non-functional

- [ ] Prebuilt fetches only (no compile)
- [ ] Unfree binaries allowed like `agy` / Cursor

## Related project memory

- ADRs: [[../foam/decisions/ADR-005-aitools-from-flake|ADR-005]], [[../foam/decisions/ADR-008-claude-grok-cli-pins|ADR-008]]

## Open questions

None (intake 2026-12-10: flake pins, aliases, min config).

## Success metrics

- `claude --version` prints a 2.x Claude Code version
- `grok --version` prints a 2.x unified channel build
- `command -v cursor-agent` resolves under `/nix/store` / `/run/current-system`

## Implementation pointer

`plans/PLAN-54-claude-grok-cli.md`
