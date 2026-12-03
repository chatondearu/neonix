# MacBook Pro A1707 (`mbp`)

NixOS for the 15-inch MacBook Pro A1707 (2016 `MacBookPro13,3` and 2017 `MacBookPro14,3`, Apple T1). The configuration is `nixosConfigurations.mbp` in the root flake.

Build it on another machine:

```sh
nix build .#nixosConfigurations.mbp.config.system.build.toplevel
```

This build machine has no BCM43602. It cannot associate to an access point. A successful build does not mean Wi-Fi joined a network.

## Install

Download the standard NixOS 26.05 ISO for `x86_64`. Do not use the T2 Linux ISO. This chassis is T1, not T2.

Keep the Apple EFI partition. Do not delete it and do not format it. Mount that partition at `/boot`. On the Mac, run `nixos-generate-config` and replace the stub `fileSystems` in `hosts/mbp/default.nix` with the generated root and ESP entries. Leave the rest of this host in place.

The bootloader is systemd-boot. `boot.loader.efi.canTouchEfiVariables` is false, so NixOS does not rewrite Apple EFI boot variables.

## On the Mac

After the installed system boots:

```sh
nmcli device wifi list
nmcli device wifi connect "SSID" --ask
speaker-test -c 2 -t wav
```

`nmcli device wifi list` should show networks. The connection should get an address. `speaker-test` should play on the internal speakers.
