# ADR-008 — Pin Claude Code and Grok Build CLIs in the flake

- **Status**: accepted
- **Date**: 2026-12-10
- **Tags**: #architecture #ai #deployment

## Context

Claude Code and the unified Grok Build CLI (ex Cursor `agent` / `cursor-agent`) are official terminal agents. Official installers are `curl | bash` into `~/.local`. This host already pins `agy` / `opencode` as store packages and forbids those installers. nixpkgs `cursor-cli` on PATH was an old Cursor CLI and collided with a user-local copy.

## Decision

- Package Claude Code and the Grok Build unified `agent-host` binary under `pkgs/`, with `sources.json` + `update.sh`, on `environment.systemPackages` via `dev/ai.nix`.
- Expose Grok as `grok`, `agent`, and `cursor-agent` (not `gork`).
- Do not install via `curl | bash`, `claude update`, or `grok update`. Disable in-binary auto-update on the wrapper. Bump with `bash pkgs/<pkg>/update.sh` then `sudo nixos-rebuild switch --flake .#neo-nix`.
- Remove nixpkgs `cursor-cli` from this host (and the patchelf 0.15.2 overlay that existed only for it).
- First login stays interactive (`claude` / `grok` in a terminal). Do not put API keys in the Nix store.

## Alternatives considered

| Alternative | Why rejected |
| ----------- | ------------ |
| `curl \| bash` / `~/.local/bin` | Escapes the generation; same rejection as `agy` |
| nixpkgs `claude-code` on 26.05 | Too old (npm-era pin); not the native 2.x CLI |
| Keep nixpkgs `cursor-cli` beside Grok | Two `cursor-agent` binaries; PATH fights |
| Use only the user Cursor CLI under `~/.local` | Not declarative; shadowed by `cursor-cli` today |

## Consequences

- **Positive**: both CLIs follow the light-pin workflow; orch can see `claude` and `agent`.
- **Negative**: ~300 MiB Grok binary in the store; first `grok` launch may unpack under `~/.grok`.
- **Constraint**: `~/.local/bin` must not shadow `/run/current-system/sw/bin` for these names if the operator still has the old Cursor CLI links.

## References

- [[ADR-005-aitools-from-flake|ADR-005]]
- https://docs.grok.com/build/whats-new
- https://code.claude.com/docs/en/setup
- `prd/PRD-54-claude-grok-cli.md`
