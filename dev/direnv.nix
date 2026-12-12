{ pkgs, ... }:

{
  # direnv: auto-load dev environments per directory
  # nix-direnv: fast nix integration (caches the shell, no reload on every cd)
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
    # DIRENV_CONFIG=/etc/direnv makes ~/.config/direnv/direnv.toml (cda.aitools.trust)
    # ineffective on NixOS; host-level stop-gap until the kit trust option sets
    # programs.direnv.settings itself (ai-dev-kit issue to be linked).
    settings.whitelist.prefix = [
      "/hdd/dev/"
      "/home/chaton/.local/state/cdamux/worktrees/"
    ];
  };

  # Hook direnv into fish
  programs.fish.interactiveShellInit = ''
    direnv hook fish | source
  '';
}
