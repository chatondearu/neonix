# PLAN-54 — Claude Code and Grok Build CLIs on neo-nix

- **Status**: done
- **PRD**: [[../prd/PRD-54-claude-grok-cli|PRD-54]]
- **Date**: 2026-12-10

## Summary

Pin Anthropic Claude Code and xAI unified Grok Build CLI as light packages (agy pattern), put them on PATH, drop nixpkgs `cursor-cli` and its patchelf overlay.

## Constraints (from ADRs)

| ADR | Constraint |
| --- | ---------- |
| [[../foam/decisions/ADR-005-aitools-from-flake|ADR-005]] | Kit skills via flake maid, not `install.sh` against home |
| [[../foam/decisions/ADR-008-claude-grok-cli-pins|ADR-008]] | Pin both CLIs in-repo; no `curl \| bash`; disable in-binary auto-update |

## Scope

### In scope

- `pkgs/claude-code` and `pkgs/grok-cli` with `sources.json` + `update.sh`
- Wire into `dev/ai.nix`; remove `cursor-cli` from `dev/default.nix` / `unstable.nix`
- `scripts/update-custom-packages.sh`, `pkgs/packaging.md`, `AGENTS.md`

### Out of scope

- Desktop app, MCP, deleting `~/.local` Cursor CLI leftovers

## Technical approach

- Claude: `downloads.claude.ai/claude-code-releases/<ver>/linux-x64/claude.zst`, wrap with `DISABLE_AUTOUPDATER=1`
- Grok: `https://x.ai/cli/unified/agent-host-<ver>-linux-x86_64` (zst/gz), wrap as `grok` + `agent` + `cursor-agent`
- Login remains interactive after switch

## Tasks

- [x] Packages answer `--version` from the store
- [x] System PATH has the three Grok names and `claude` (built generation)
- [x] `cursor-cli` is gone from overlays and `systemPackages`
- [x] Light update script lists both new packages
- [x] Docs/ADR describe bump + no curl install

## Risks & mitigations

| Risk | Mitigation |
| ---- | ---------- |
| Bun Claude binary breaks if autoPatchelf rewrites SEA | Wrapper without mutating bytecode; match nixpkgs only if needed |
| `~/.local/bin/cursor-agent` shadows the store | Document PATH; do not delete user files |
| Grok first launch unpacks a runtime | Writable `$HOME/.grok` (default) |

## Test plan

- [x] `nix build` / `nixos-rebuild build --flake .#neo-nix` includes the packages
- [x] After switch: `claude --version`, `grok --version` (2.x)

## Verification

- [x] Format Nix with alejandra
- [x] Update foam / ADR-008
