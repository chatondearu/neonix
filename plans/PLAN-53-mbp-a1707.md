# PLAN-53 — A1707 NixOS host with Wi-Fi and speakers

- **Status**: in-progress
- **PRD**: [[../prd/PRD-52-mbp-a1707|PRD-52]]
- **GitHub**: [#53](https://github.com/chatondearu/neonix/issues/53)
- **Date**: 2026-12-03

## Summary

Add a root-flake NixOS configuration `mbp` for the 15-inch MacBook Pro A1707. Travel desktop, SPI keyboard in the initrd, BCM43602 firmware plus the published board file, and the patched CS8409 speaker module. The toplevel must build on neo-nix. Joining an access point and hearing sound happen on the Mac, and the README says how to check both.

## Constraints (from ADRs)

| ADR | Constraint |
| --- | ---------- |
| [[../foam/decisions/ADR-003-nvme-system-migration\|ADR-003]] | neo-nix disk layout is untouched |
| [[../foam/decisions/ADR-004-luks-lvm-hibernate\|ADR-004]] | neo-nix LUKS and hibernate setup is untouched |
| [[../foam/decisions/ADR-005-aitools-from-flake\|ADR-005]] | ai-dev-kit stays the neo-nix flake input. This host does not import the kit |

No accepted ADR describes a second NixOS host. Do not invent one in this change.

## Scope

### In scope

- A new `nixosConfigurations.mbp` on `x86_64-linux` using the existing nixpkgs pin
- Host modules for boot, SPI keyboard, Intel display, NetworkManager, the Wi-Fi board file, the CS8409 module, the user, Tailscale, and a travel dev/desktop slice
- A stub hardware configuration the toplevel can build
- A host README with the install and on-Mac checks
- Build checks listed in the test plan

### Out of scope

- Editing neo-nix behavior, `system/boot.nix`, `system/gpu.nix`, gaming, streaming, `dev/ai.nix`, `system/secrets.nix`, `system/network.nix`
- nixos-hardware profiles `apple-t2` and `apple-macbook-pro-14-1`
- `nixos/hosts/mouta`, `nixos/hosts/dc-cache`, `nixos/hosts/pi-sound`
- Installing onto the Mac, Touch Bar, Touch ID, webcam
- Packaging `mbp143-wifi` (it reads the SROM on the machine). The published MacBookPro13,3 board file is the Wi-Fi slice

## Technical approach

One new host attribute in the root flake, beside `neo-nix`, with its own module list. Reuse a module only when importing it does not pull Limine, NVIDIA, CUDA, secrets, or the neo-nix hostname.

Hardware facts the modules must encode:

- Bootloader is systemd-boot. `boot.loader.efi.canTouchEfiVariables` stays false so NixOS does not rewrite Apple EFI variables.
- Initrd kernel modules: `applespi`, `spi_pxa2xx_platform`, `intel_lpss_pci`, `applesmc`.
- Internal panel on Intel modesetting. Leave the AMD GPU to the kernel's runtime power management. Do not import the NVIDIA module.
- `hardware.enableRedistributableFirmware` and Intel microcode.
- Wi-Fi chip BCM43602, driver `brcmfmac` (not b43). linux-firmware's blob is not enough: without a board file, 5 GHz often does not register and association is unreliable. Install the MacBookPro13,3 board file published in `dnlbtz/mbp143-wifi` `board/fixed.txt` (MIT; the firmware `.bin` in that repo stays out). Fetch it by pinned URL. Install the same text as:
  - `brcm/brcmfmac43602-pcie.txt`
  - `brcm/brcmfmac43602-pcie.Apple Inc.-MacBookPro13,3.txt`
  - `brcm/brcmfmac43602-pcie.Apple Inc.-MacBookPro14,3.txt`
- `boot.extraModprobeConfig` includes `options brcmfmac feature_disable=0x82000`.
- NetworkManager on, Wi-Fi powersave off (`wifi.powersave = 2`). Hostname `mbp`. OpenSSH on port 22, keys only, user `chaton`.
- Audio: out-of-tree `snd-hda-codec-cs8409` from `davidjo/snd_hda_macbookpro`, built as an external module against this host's kernel. It must land on the module path searched before the in-tree codec (the in-tree one binds and stays silent). If that codec is built into the kernel (`=y`) rather than a module, stop and report blocked instead of shipping a silent codec.
- Travel slice: user `chaton`, Tailscale client with the existing Headscale URL and `--accept-dns=false`, git, direnv, helix, mise, and the niri session when those modules evaluate on their own. Drop any import that requires NVIDIA, a secret, or the neo-nix hostname.
- Stub root and ESP by filesystem label, documented as replaced by `nixos-generate-config` on the machine. `system.stateVersion = "26.05"`.

## Tasks

- [x] The root flake evaluates a `nixosConfigurations.mbp` whose hostname is `mbp` and whose bootloader is systemd-boot with EFI variable writes off
- [x] The initrd module list contains the SPI keyboard modules named above
- [x] Importing this host does not change the neo-nix toplevel attribute (neo-nix still evaluates)
- [x] The firmware closure contains `brcmfmac43602-pcie.bin` and the three board-file names, and the modprobe config contains `feature_disable=0x82000`
- [x] NetworkManager is enabled and Wi-Fi powersave is off
- [x] The patched CS8409 `.ko` is present on the pre-in-tree module path of the built system
- [x] The host README names the standard NixOS 26.05 ISO, the Apple EFI partition to keep, and the on-Mac checks: `nmcli device wifi list`, a connection, and a speaker test
- [x] The test plan commands pass

## Risks & mitigations

| Risk | Mitigation |
| ---- | ---------- |
| Stock firmware looks present while 5 GHz never registers | The acceptance check requires the board file names, not only the `.bin` |
| In-tree CS8409 wins and speakers stay silent | Acceptance requires the patched `.ko` ahead of the in-tree module; a built-in codec is a blocked stop |
| A shared module pulls NVIDIA, secrets, or hostname `neo-nix` | Do not import those modules; copy the few settings this host needs |
| The radio cannot be tested here | README carries the on-Mac check. The build does not claim an association |

## Test plan

Seam: the flake outputs `nixosConfigurations.mbp` and `nixosConfigurations.neo-nix`. Observe the built toplevel closure and the evaluated options, not module internals.

- [x] `nix build .#nixosConfigurations.mbp.config.system.build.toplevel`
- [x] `nix eval --raw .#nixosConfigurations.neo-nix.config.system.build.toplevel.outPath` prints a store path
- [x] From the `mbp` toplevel, the firmware tree contains `brcmfmac43602-pcie.bin` and the three `brcmfmac43602-pcie*.txt` names
- [x] The built `/etc/modprobe.d` (or `boot.extraModprobeConfig` in the closure) contains `feature_disable=0x82000`
- [x] The built system contains the patched `snd-hda-codec-cs8409.ko` on the extra-module path
- [x] `nix eval` of `mbp` reports `networking.hostName` = `mbp`, NetworkManager enabled, systemd-boot enabled, Limine disabled

## Verification

- [x] Commands in the test plan pass on this worktree
- [x] `alejandra` on touched Nix files
- [x] No ADR added
