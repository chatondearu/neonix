# 15-inch MacBook Pro A1707 (2016 MacBookPro13,3 and 2017 MacBookPro14,3).
# Apple T1, not T2. Do not import the nixos-hardware T2 or 14,1 profiles.
{
  config,
  lib,
  pkgs,
  ...
}: let
  # MIT text from dnlbtz/mbp143-wifi. The firmware .bin in that repo stays out.
  boardRev = "cdb4ea94189015512953ee191942f699f367cb4b";
  boardFile = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/dnlbtz/mbp143-wifi/${boardRev}/board/fixed.txt";
    hash = "sha256-U1FX7cRPcLE+t2FgYVccX4PDNRvJzBuYTSKi9m8ShMo=";
  };
  brcmBoard = pkgs.runCommand "brcmfmac43602-mbp-board" {} ''
    mkdir -p "$out/lib/firmware/brcm"
    for name in \
      "brcmfmac43602-pcie.txt" \
      "brcmfmac43602-pcie.Apple Inc.-MacBookPro13,3.txt" \
      "brcmfmac43602-pcie.Apple Inc.-MacBookPro14,3.txt"
    do
      cp ${boardFile} "$out/lib/firmware/brcm/$name"
    done
  '';
  cs8409 = config.boot.kernelPackages.callPackage ./cs8409.nix {};
  sshKeys = import ../../nixos/common/ssh-keys.nix;
in {
  imports = [
    # niri and DMS packages are exposed by this overlay.
    ../../unstable.nix
    ../../nix.nix
    ../../users.nix
    ../../system/locale.nix
    ../../system/tailscale.nix
    ../../dev/direnv.nix
    ../../dev/helix.nix
    ../../dev/mise.nix
    ../../desktop/default.nix
  ];

  # niri.nix ships an NVIDIA egl-wayland profile. This host has no NVIDIA driver.
  environment.etc."nvidia/nvidia-application-profiles-rc.d/50-limit-free-buffer-pool-in-wayland-compositors.json".enable = false;

  assertions = [
    {
      # A built-in codec binds first and stays silent. Stop instead of shipping that.
      assertion =
        (config.boot.kernelPackages.kernel.configfile.structuredConfig.SND_HDA_CODEC_CS8409.tristate or null) == "m";
      message = "In-tree snd-hda-codec-cs8409 is not a module. Refusing to ship a silent built-in codec.";
    }
  ];

  networking.hostName = "mbp";

  networking.networkmanager.enable = true;
  # NetworkManager documents 2 as powersave disabled.
  networking.networkmanager.wifi.powersave = false;

  services.openssh = {
    enable = true;
    ports = [22];
    openFirewall = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      AllowUsers = ["chaton"];
    };
  };

  users.users.chaton.openssh.authorizedKeys.keys = [sshKeys.userKeys.neonix];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = false;
  boot.loader.limine.enable = false;
  boot.loader.grub.enable = false;

  # Loaded in the initrd so the SPI keyboard exists at the passphrase prompt.
  boot.initrd.kernelModules = [
    "applespi"
    "spi_pxa2xx_platform"
    "intel_lpss_pci"
    "applesmc"
  ];

  # Internal panel. The AMD GPU stays on the kernel's runtime power management.
  services.xserver.videoDrivers = ["modesetting"];
  hardware.graphics.enable = true;

  hardware.enableRedistributableFirmware = true;
  hardware.cpu.intel.updateMicrocode = true;
  # zstd compression renames the blob and the board files. brcmfmac probes these names.
  hardware.firmwareCompression = "none";
  hardware.firmware = [brcmBoard];

  boot.extraModprobeConfig = ''
    options brcmfmac feature_disable=0x82000
  '';

  boot.extraModulePackages = [cs8409];

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };
  security.rtkit.enable = true;

  environment.systemPackages = with pkgs; [
    git
    alsa-utils
  ];

  # nixos-generate-config replaces these labels on the machine.
  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/boot";
    fsType = "vfat";
  };

  system.stateVersion = "26.05";
}
