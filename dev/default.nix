{
  lib,
  pkgs,
  ...
}: let
  identity = import ./../identity.nix;
in {
  environment.systemPackages = with pkgs;
    [
      git
      gh
      gnupg
      pinentry-curses
      lazygit
      android-tools # For ADB (uaccess handled by systemd 258)

      # Flake uses nixos-unstable, so these are already unstable packages
      (pkgs.unstable.callPackage ../pkgs/cursor/default.nix {})

      # gitnexus - https://github.com/abhigyanpatwari/GitNexus
      #(pkgs.unstable.callPackage ../pkgs/gitnexus/default.nix { })
    ]
    ++ (with unstable; [
      cursor-cli

      godot
      godot-mcp
      pixelorama

      #TODO add Crocotile, itch.io
    ]);

  programs.git = {
    enable = true;
    config =
      lib.recursiveUpdate
      {
        user = {
          name = identity.githubUser;
          email = identity.githubEmail;
        };

        safe.directory = "/etc/nixos";
        init.defaultBranch = "main";
        # Do not set push.autoSetupRemote: the ai-dev-kit worker push guard (ADR-019) refuses every push while it is on.
      }
      (lib.optionalAttrs (
          (identity ? githubSshSigningKey) && (identity.githubSshSigningKey != "")
        ) {
          user.signingkey = identity.githubSshSigningKey;
          commit.gpgsign = true;
          tag.gpgSign = true;
          gpg.format = "ssh";
        });
  };

  imports = [
    ./podman.nix
    ./ai.nix
    ./ai-gaming.nix
    ./aitools.nix
    ./helix.nix
    ./direnv.nix
    ./mise.nix
  ];
}
