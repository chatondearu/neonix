# Flake update release notes: ai-dev-kit (cdamux 0.1.0)

## Metadata

- Date: 2026-12-23
- Branch: worker/r-44fm0/kit-bump2

## Inputs updated

- `ai-dev-kit`: `0bbcacb` -> `779237d` (cdamux 0.1.0)
- No other input changed.

## Build and switch validation

- `sudo nixos-rebuild switch --flake .#neo-nix`: done by the maintainer
- `cdamux --version` after the switch: `0.1.0`
- Smoke tests and functional checks: not run

## Decision

- Keep current lockfile: yes
- Rollback needed: no
