# AGENTS.md

This file provides guidelines for agentic coding tools (like opencode) working in this repository.

## Build, Lint, and Test Commands

verify: nix build .#nixosConfigurations.neo-nix.config.system.build.toplevel --no-link

### NixOS Configuration
- **Build system configuration**: `nix build`
- **Apply configuration**: `sudo nixos-rebuild switch --flake .#neo-nix`
- **Check for configuration errors**: `nix-instantiate --eval -E 'with import ./.; config'`
- **Format Nix files**: `alejandra` (installed as system package)

### Development Tools
- **Enter development shell**: Use direnv with `.envrc` files in project directories
- **List installed packages**: `nix-env -p /nix/var/nix/profiles/system --list-generations`

## Code Style Guidelines

### Nix Language Conventions
- **Formatting**: Use `alejandra` for consistent formatting
- **Imports**: Prefer absolute paths over relative paths in imports
- **Attribute Sets**: Use concise syntax, avoid unnecessary newlines
- **Comments**: Use `#` for comments, keep them concise and relevant

### Editor Configuration (Helix)
- **Theme**: `catppuccin_mocha`
- **Line numbers**: Relative line numbers enabled
- **Mouse support**: Enabled
- **Rulers**: Set at 80 and 120 characters
- **Soft wrap**: Enabled for better readability

### Language-Specific Settings

#### Nix
- **Formatter**: `nixfmt-rfc-style`
- **Auto-format**: Enabled on save

#### Rust
- **Auto-format**: Enabled (uses rustfmt)

#### TOML/Markdown/YAML
- **Formatters**: `taplo`, `marksman`, `yaml-language-server` respectively
- **Auto-format**: Enabled where applicable

## Project Structure

### Directory Layout
```
/home/chaton/etc/nixos/
├── configuration.nix          # Main NixOS configuration
├── flake.nix                  # Flake definition with inputs
├── hardware-configuration.nix  # Hardware-specific settings
├── users.nix                  # User configurations
├── system/                    # System-level configurations
│   ├── boot.nix               # Bootloader settings
│   ├── locale.nix             # Locale configuration
│   └── ...
├── desktop/                   # Desktop environment configs
├── dev/                       # Development tools and settings
│   ├── helix.nix              # Helix editor config
│   ├── ai.nix                 # AI tooling setup
│   └── ...
├── gaming/                    # Gaming-related configurations
├── hosts/                     # Non-NixOS machines (declarative deploy from neo-nix)
│   ├── nas/                   # Synology DSM — Docker stacks, nix run .#deploy
│   ├── motoko/                # Motoko prod Debian — SSH + motoko-ops bootstrap (see README)
│   └── xteink/                # Xteink e-reader — backup / flash CrossPoint firmware (see README)
└── virtual-envs/              # Virtual environment setups
    ├── templates/             # Some templates to use in dev projects as environment setup
    │   ├── fullstack/         # Full-stack dev environment
    │   └── ...
    ├── certbot/               # Certbot configuration with custom commands
    └── ...
```

### Key Files
- **flake.nix**: Defines Nix inputs and outputs, including system configurations
- **configuration.nix**: Main imports for system configuration
- **hardware-configuration.nix**: Auto-generated hardware settings (do not edit manually)
- **users.nix**: User-specific configurations and package installations

### NixOS Flakes Workflow (No Home Manager, Using nix-maid)

This configuration uses **NixOS with flakes** as the primary workflow, **without Home Manager**. Instead, the setup relies on [nix-maid](https://github.com/viperML/nix-maid) to personalize configuration files and user-specific settings that are not managed by the standard system configuration.

#### Core Workflow

1. **Edit system configuration:**
   - Main system settings are managed in `configuration.nix` and supplementary `.nix` modules inside the `/system/`, `/desktop/`, `/dev/`, etc. directories.
   - Do **not** use or configure `home-manager` modules. Personal dotfiles and user config are not handled by Home Manager here.

2. **Personalization with nix-maid:**
   - User-level dotfiles, non-system configuration files, and user scripts are managed via `nix-maid`.
   - Add `nix-maid` modules or managed files under the appropriate location, typically referenced via `nix-maid.nixosModules.default` in `flake.nix`.
   - To add managed files, use the nix-maid mechanisms (see nix-maid documentation) instead of placing them in Home Manager modules.

3. **Build, Test, and Apply:**
   - Build and check the current configuration:
     ```sh
     nixos-rebuild build --flake .#neo-nix
     ```
   - Switch (apply the configuration):
     ```sh
     sudo nixos-rebuild switch --flake .#neo-nix
     ```
   - You can validate/evaluate your configuration without building:
     ```sh
     nix-instantiate --eval -E 'with import ./.; config'
     ```

4. **Flake Management:**
   - Lock/update flake inputs:
     ```sh
     nix flake update
     ```
   - Add or update system modules in the `flake.nix`'s outputs.

5. **User-Specific Configuration:**
   - All dotfiles and scripts for specific users should be organized within the appropriate nix-maid structure. Update your `flake.nix` to include or reference these as needed.
   - Avoid using Home Manager commands or configuration files.

6. **Consistent Formatting:**
   - Use `alejandra .` to format all Nix files before committing.

#### Summary

- **Flakes-powered** declarative configuration, without Home Manager
- **nix-maid** is used for user-level configuration, dotfiles, and local scripts
- System-wide settings live in traditional NixOS modules
- All configuration and personalization tracked in the flake for reproducibility

## Best Practices

### NixOS-Specific
1. **Immutable infrastructure**: Treat system configuration as code
2. **Atomic updates**: Use `nixos-rebuild switch` for atomic system changes
3. **Backup flakes**: Regularly commit flake.lock to ensure reproducible builds
4. **Test configurations**: Use `nix-instantiate --eval` to validate before applying

### Code Quality
1. **Consistent formatting**: Always run formatters before committing
2. **Type safety**: Leverage Nix's type system for configuration validation
3. **Documentation**: Add comments for complex or non-obvious configurations
4. **Modularity**: Break down large configurations into smaller, focused files

### Security
1. **Secrets management**: Use `secrets.nix` for sensitive data (never commit secrets)
2. **Minimal privileges**: Follow principle of least privilege in user configurations
3. **Regular updates**: Keep Nixpkgs inputs updated for security patches
4. **Audit changes**: Review all configuration changes before applying to system

## Tooling Integration

### Helix Editor
- Configured via `helix.nix` with global settings
- Project-specific LSPs loaded through direnv
- Keybindings:
  - `C-g`: Save all, run lazygit, reload files
  - `space e`: Open file with yazi file manager

### Git Configuration
- User name and email set via secrets.nix
- Default branch: `main`
- Integrated with gh CLI for GitHub operations

### AI Tool
- Configured in `dev/ai.nix` and `dev/aitools.nix`
- **ai-dev-kit** is the flake input `ai-dev-kit` only ([[foam/decisions/ADR-005-aitools-from-flake|ADR-005]]). Skills via kit `nix/maid.nix` with `repoPath = inputs.ai-dev-kit` (do not import kit `nixosModules.default`: second nix-maid). Do not point `repoPath` at a local clone and do not run `install.sh` against this home for kit skills. Host-only extras overlay nix-maid from this repo. Kit skills also link into `~/.gemini/config/skills` (Antigravity CLI).
- **agy** is on PATH from this flake (`pkgs/agy`, light pin). First login is interactive Google OAuth: run `agy` once in a terminal. Store path is immutable — do not use `agy update` or `curl | bash`; bump with `bash pkgs/agy/update.sh` then `sudo nixos-rebuild switch --flake .#neo-nix`.
- **claude** (Claude Code) and **grok** (Grok Build unified CLI, aliases `agent` / `cursor-agent`) are light pins (`pkgs/claude-code`, `pkgs/grok-cli`; [[foam/decisions/ADR-008-claude-grok-cli-pins|ADR-008]]). First login is interactive: run `claude` and `grok` once. Do not use `curl | bash`, `claude update`, or `grok update`; bump with `bash pkgs/claude-code/update.sh` / `bash pkgs/grok-cli/update.sh` then switch. nixpkgs `cursor-cli` is not on this host. If `~/.local/bin/cursor-agent` still exists, it can shadow the store binary — prefer `/run/current-system/sw/bin`.
- opencode.json defines model providers and settings
- Models available:
  - see `dev/llama-swap/config.yaml.template` (benched in `plans/PLAN-68-llm-model-refresh.md`)
- **neomind live path:** `services.neomind` (system unit, `User=chaton`, package `neomind-desktop`, hive **channel canary** via `NEOMIND_CHANNEL`). Unit PATH must see host `cdamux`. Unit must not PrivateTmp (tmux socket in `/tmp`). The cdamux state dir must be writable in the unit (`cdamuxHome` or ReadWritePaths). Do not run `~/.local/share/neomind/run-live.sh` (cargo) beside it. After the first `sudo nixos-rebuild switch --flake .#neo-nix` that enables the unit, stop `run-live.sh` so only systemd remains. Updates: after a `--canary` publish (or anytime — flake follows git **main**, no `v*` pin): `nix flake update neomind && sudo nixos-rebuild switch --flake .#neo-nix`. A later GitHub `v*` release must not auto-flip this host to prod.
- **Kit updates:** `nix flake update ai-dev-kit && sudo nixos-rebuild switch --flake .#neo-nix`. `neo-update-light` also bumps `ai-dev-kit` (not the rest of flake.lock). Input follows git **main**, no `v*` pin — lock only changes when origin is ahead.
- **ai-gaming** (`dev/ai-gaming.nix`, [[plans/PLAN-69-ai-gaming-mode|PLAN-69]]): `ai-gaming on|off|status` stops/starts `llama-swap` and `whisper-cpp-asr` to free VRAM, no sudo (polkit grant limited to those two units, user chaton). Steam launch option `gamemoderun %command%` runs `on --auto` / `off --auto`; `off --auto` never undoes a manual `on`. While on, neomind (local models) and dictation (STT + cleanup) are unavailable. Self-check: `bash scripts/ai/ai-gaming/test_ai_gaming.sh`.

### Setting Up a new template for dev Projects or a one-time application
1. Create a new directory under `virtual-envs/` or `virtual-envs/templates/`
2. Add a `flake.nix` with project-specific dependencies
3. Create a `shell.nix` for development environment
4. Add `.envrc` for direnv integration:
   ```bash
   use flake
   ```
5. Commit the new files to version control

## Troubleshooting

### Common Issues
- **Configuration errors**: Run `nix-instantiate --eval` to catch issues early
- **Missing dependencies**: Check flake inputs and system packages
- **Formatting problems**: Ensure alejandra/nixfmt are in PATH
- **LSP not activating**: Verify binary exists in PATH for the language server

### Debugging Commands
- `nixos-rebuild build-vm --keep-failed`: Build in a VM to test changes safely
- `nix flake metadata`: Check flake inputs and dependencies
- `nix store gc --print-dead`: Identify unused store paths (cleanup)
- `journalctl -xe`: View system logs for errors

## Project-specific notes

- **Root disk:** neo-nix boots from WD_BLACK SN850X 1T (LUKS `cryptroot` → LVM `vg0`). SanDisk 480G (`1948B0800288`) is an empty spare (wiped 2026-11-25, no ESP). Layout: `playbooks/nvme-root-migration.md`, [[foam/decisions/ADR-003-nvme-system-migration|ADR-003]], [[foam/decisions/ADR-004-luks-lvm-hibernate|ADR-004]].
- **cdamux state:** `cda.aitools.cdamux.home` = `/home/chaton/.local/state/cdamux` (`CDAMUX_HOME`, kit #391). Same path as the XDG fallback; export is so spawned panes inherit it.
- **mbp:** `nixosConfigurations.mbp` is the 15-inch MacBook Pro A1707 (Apple T1). Modules and the install README are `hosts/mbp/`. Do not import `system/boot.nix`, `system/gpu.nix`, `system/network.nix`, or `system/secrets.nix` into that host.

## References
- [NixOS Manual](https://nixos.org/manual/)
- [nix-maid documentation](https://github.com/viperML/nix-maid)
- [Alejandra Formatter](https://github.com/kamadorueda/alejandra)
- [Helix Editor](https://helix-editor.com/)
