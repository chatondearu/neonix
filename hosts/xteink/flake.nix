{
  description = "Flash CrossPoint Reader on an Xteink e-reader (backup, flash, restore)";

  inputs.nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

  outputs = {nixpkgs, ...}: let
    system = "x86_64-linux";
    pkgs = nixpkgs.legacyPackages.${system};

    # Pinned release. sha256 = the asset "digest" published by the GitHub API.
    version = "2.1.0";
    firmware = asset: sha256:
      pkgs.fetchurl {
        url = "https://github.com/crosspoint-reader/crosspoint-reader/releases/download/${version}/crosspoint-${version}-${asset}.bin";
        inherit sha256;
      };
    x3x4 = firmware "x3-x4" "84a98c7ec30b6577f15c9fa8dd83304b46952bff47e941ff794d428dc3021cb0";
    x4pro = firmware "x4pro" "e815cb538285c64ec8c532bcb5b91fd327cfb2f83ae3174f2802fe005199b771";
    x4c = firmware "x4c" "ec3eeadc15388c5eaf456c2ec2ebdeea0f16116c0286db70e77b9aee8ceec461";

    xteink = pkgs.writeShellApplication {
      name = "xteink";
      runtimeInputs = [pkgs.esptool pkgs.coreutils pkgs.gnugrep pkgs.gnused];
      text = ''
        FW_X3X4=${x3x4}
        FW_X4PRO=${x4pro}
        FW_X4C=${x4c}
        FW_VERSION=${version}
        ${builtins.readFile ./xteink.sh}
      '';
    };

    app = cmd: description: {
      type = "app";
      program = "${pkgs.writeShellScript "xteink-${cmd}" ''exec ${xteink}/bin/xteink ${cmd} "$@"''}";
      meta = {inherit description;};
    };
  in {
    packages.${system}.default = xteink;

    apps.${system} = {
      info = app "info" "Read chip, MAC, security state and flash size";
      backup = app "backup" "Dump the full 16 MB flash and verify it";
      flash = app "flash" "Flash the pinned CrossPoint release (needs a backup)";
      restore = app "restore" "Write a full backup back to the device";
    };

    checks.${system}.guards =
      pkgs.runCommand "xteink-guards" {nativeBuildInputs = [pkgs.bash pkgs.util-linux];} ''
        bash ${./test_xteink.sh} ${./xteink.sh}
        touch $out
      '';
  };
}
