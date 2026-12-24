{ lib, pkgs, ... }:

{
  users.users.chaton = {
    isNormalUser = true;
    description = "Chaton";
    extraGroups = [
      "networkmanager"
      "wheel"
      "adbusers"
      "video"
      "input"
      "uinput"
      "greeter"
      "podman"
      "audio"
      "render"
      # Polkit allows GameMode pkexec helpers only for this group (see gamemode.rules).
      "gamemode"
    ];
    openssh.authorizedKeys.keys = [
      # pixel-7-pro (Termius)
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBGWEhrROiV9Knq4vPUQjH7o31oX9H2U15PZTW9GIhPl"
    ];
  };

  environment.etc."accounts-service/users/chaton".text = ''
    [User]
    Icon=/var/lib/AccountsService/icons/chaton
    SystemAccount=false
  '';

  systemd.tmpfiles.rules = [
    "L /var/lib/AccountsService/icons/chaton - - - - ${./assets/avatar.png}"
    "L /home/chaton/.face.icon - - - - ${./assets/avatar.png}"
  ];
}
