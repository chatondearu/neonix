{
  lib,
  pkgs,
  ...
}: let
  identity = import ./../identity.nix;
  # Public half of identity.githubSshSigningKey, for local verification (%G?).
  allowedSigners = pkgs.writeText "allowed_signers" ''
    ${identity.githubEmail} namespaces="git" ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMCuG8fz3Bx74u9IivnC8ZFUBxrg0c6ZWtKpqk7RVbHH
  '';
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
          gpg.ssh.allowedSignersFile = "${allowedSigners}";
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
