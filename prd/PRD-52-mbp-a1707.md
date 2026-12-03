# PRD-52 — NixOS host for the MacBook Pro A1707

- **Status**: approved
- **GitHub**: [#52](https://github.com/chatondearu/neonix/issues/52)
- **Date**: 2026-12-03
- **Tags**: #product #deployment

## Problem

This repo builds one NixOS machine, `neo-nix`. The 15-inch MacBook Pro A1707 (2016 `MacBookPro13,3` and 2017 `MacBookPro14,3`, Apple T1, Intel HD 630 plus AMD Radeon Pro, Broadcom BCM43602) has no configuration. A stock NixOS image leaves the internal keyboard dead at the LUKS prompt, the speakers silent, and Wi-Fi too weak to join a network: linux-firmware ships the BCM43602 blob without the board file this chassis probes.

## Goals

- [ ] `nixosConfigurations.mbp` is a second build in the root flake, on the same nixpkgs pin as neo-nix
- [ ] The host is a travel slice: graphical session, git and dev tools, Tailscale, NetworkManager
- [ ] The internal keyboard works in the initrd
- [ ] The firmware closure contains the BCM43602 blob and a board file under every name `brcmfmac` probes on these two model strings, and the modprobe option required for WPA association is set
- [ ] The patched CS8409 codec is the module on the path the kernel searches first, so speakers can come up
- [ ] A host README tells a human how to install from the standard NixOS 26.05 ISO without erasing the Apple EFI partition, then how to check Wi-Fi and speakers on the Mac

## Non-goals

- Switching or refactoring the running neo-nix host
- nix-darwin, a T2 kernel, or the t2linux ISO
- Importing nixos-hardware `apple-macbook-pro-14-1` or `apple-t2` as this machine
- Reviving `nixos/hosts/mouta` or `nixos/hosts/dc-cache`
- CUDA, gaming, streaming, local LLMs, neomind, neo-nix agenix secrets
- Touch Bar, Touch ID, webcam
- The on-device SROM firmware calibrator (`mbp143-wifi`)
- Installing NixOS onto the Mac, or associating to an access point, from the neo-nix build machine

## Users & scenarios

| Persona | Scenario |
| ------- | -------- |
| Owner | Builds `mbp` on neo-nix, writes the standard 26.05 ISO to a USB stick, keeps the Apple EFI partition, installs |
| Owner | After boot, `nmcli device wifi list` shows networks and a connection gets an address |
| Owner | Speakers produce sound from the patched CS8409 codec |

## Requirements

### Functional

- [ ] Hostname `mbp`, systemd-boot, EFI variables not written by the installer (`boot.loader.efi.canTouchEfiVariables = false`)
- [ ] Initrd kernel modules include `applespi`, `spi_pxa2xx_platform`, `intel_lpss_pci`
- [ ] `hardware.enableRedistributableFirmware` so `brcmfmac43602-pcie.bin` is in the firmware closure
- [ ] The MacBookPro13,3 board file (the published fallback that registers 5 GHz on this family) is installed as `brcmfmac43602-pcie.txt`, `brcmfmac43602-pcie.Apple Inc.-MacBookPro13,3.txt`, and `brcmfmac43602-pcie.Apple Inc.-MacBookPro14,3.txt`
- [ ] `options brcmfmac feature_disable=0x82000`
- [ ] NetworkManager enabled, Wi-Fi powersave off
- [ ] Patched `snd-hda-codec-cs8409` from davidjo/snd_hda_macbookpro built against the host kernel and installed ahead of the in-tree codec
- [ ] Travel slice only: niri session if those modules evaluate, plus git, direnv, helix, mise, and Tailscale. No Limine, NVIDIA, CUDA, gaming, streaming, `dev/ai.nix`, or `system/secrets.nix`
- [ ] Stub filesystems so the toplevel builds before `nixos-generate-config` replaces them on the Mac

### Non-functional

- [ ] `neo-nix` still evaluates
- [ ] The build check proves the blob, the three board-file names, the modprobe line, and the patched `.ko`. It does not claim the radio associated
- [ ] The README states that limit and gives the on-Mac commands

## Related project memory

- ADRs: none govern a second host. [[../foam/decisions/ADR-003-nvme-system-migration|ADR-003]], [[../foam/decisions/ADR-004-luks-lvm-hibernate|ADR-004]], and [[../foam/decisions/ADR-005-aitools-from-flake|ADR-005]] stay neo-nix-only and must not be rewritten for this host.
- The May 2026 multi-host skeletons under `nixos/hosts/` (`pi-sound` is a separate flake; `mouta` and `dc-cache` do not evaluate) are not the pattern. `mbp` is a `nixosConfigurations` entry in the root flake.

## Open questions

None. 2016 and 2017 share this module. The model string is recorded when `nixos-generate-config` runs on the machine.

## Success metrics

- The `mbp` toplevel builds on neo-nix
- The closure contains the Wi-Fi firmware names and the patched codec
- The README is enough for the owner to install and run the two on-Mac checks

## Implementation pointer

`plans/PLAN-53-mbp-a1707.md`
