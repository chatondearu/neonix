To see what is inside a .deb before installing it in nixos :

```bash
nix-shell -p dpkg
dpkg -c ./application-name.deb
```

## Custom packages update strategy


| Package             | Source                                                     | `update.sh`                                         |
| ------------------- | ---------------------------------------------------------- | --------------------------------------------------- |
| `cursor`            | Cursor API (AppImage)                                      | `nix-prefetch-url` (~seconds)                       |
| `opencode`          | GitHub release `opencode-linux-x64.tar.gz`                 | `nix-prefetch-url` (~seconds)                       |
| `agy`               | GitHub release `agy_cli_linux_x64.tar.gz`                  | `nix-prefetch-url` (~seconds)                       |
| `claude-code`       | Anthropic `linux-x64/claude.zst`                           | `nix-prefetch-url` (~seconds)                       |
| `grok-cli`          | x.ai unified `agent-host-*-linux-x86_64.zst`               | `nix-prefetch-url` (large)                          |
| `gitnexus`          | npm tarball + GitHub `package-lock.json`                   | `nix-prefetch-url` + `prefetch-npm-deps` (~seconds) |
| `OpenAgentsControl` | GitHub release `install.sh`                                | `nix-prefetch-url` (~seconds)                       |
| `llama-swap`        | GitHub release tarball                                     | `nix-prefetch-url` (~seconds)                       |
| `ollama`            | GitHub release `ollama-linux-amd64.tar.zst`                | `nix-prefetch-url` (~seconds)                       |
| `llama-cpp`         | nixpkgs CUDA build **or** CPU prebuilt `b`* ubuntu tarball | see `pkgs/llama-cpp/sources.json`                   |


### AI stack build cost (`dev/ai.nix`, `dev/ai-llama.nix`)


| Component                                  | Cost            | Notes                                                                     |
| ------------------------------------------ | --------------- | ------------------------------------------------------------------------- |
| `llama-cpp` (`nixpkgs-cuda`)               | High compile    | Only GPU path for `llama-server`; build with `nix build .#llama-cpp-cuda` |
| `llama-cpp` (`prebuilt-cpu`)               | Fast            | Official ubuntu binaries, **no CUDA**                                     |
| `llama-swap`, `ollama`, `opencode`, `agy`, `claude-code`, `grok-cli` | Fast | Prebuilt releases |
| `faster-whisper` + `large-v3-turbo` + CUDA | Service closure | Not enabled (ADR-007). Model download only if the unit is turned back on |
| `piper` + CUDA                             | Medium          | Voice model download at runtime                                           |
| `openwakeword`                             | Low             |                                                                           |


### Avoid rebuilding CUDA on every `neo-switch`

Nix only rebuilds derivations whose inputs changed. To skip the slow llama stack when updating other apps:

1. **Disable llama in the system closure** (fastest for daily switches): set `neo.ai.llama.enable = false` in your configuration.
2. **Update apps without touching nixpkgs / llama-cpp:**
  ```bash
   neo-update-light   # app pins + ai-dev-kit only (no nixpkgs / llama-cpp)
  ```
3. **Build llama-cpp once, then pin** (survives `nix flake update` until you change the pin):
  ```bash
   neo-build-llama
   # copy store path into config → neo.ai.llama.package = /nix/store/…;
  ```
4. **Do not** run `nix flake update` before a quick switch unless you accept rebuilding CUDA-dependent packages.

Run all custom package updates from the repo root:

```bash
bash scripts/update-custom-packages.sh
```

Options: `--light`, `--no-flake`, `--flake-only`, `--build`, `--dry-run` (see script `--help`).

Individual packages:

```bash
bash pkgs/cursor/update.sh
bash pkgs/opencode/update.sh
bash pkgs/agy/update.sh
bash pkgs/claude-code/update.sh
bash pkgs/grok-cli/update.sh
bash pkgs/gitnexus/update.sh
bash pkgs/OpenAgentsControl/update.sh
nix flake update
```

