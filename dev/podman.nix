{pkgs, ...}: {
  virtualisation.docker.enable = false;

  virtualisation.podman = {
    enable = true;
    dockerCompat = true;
    defaultNetwork.settings.dns_enabled = true;
    extraPackages = with pkgs; [podman-compose];
  };

  # Point Docker API clients (docker-compose) at the rootless user socket.
  # The podman module already enables the user podman.socket.
  environment.extraInit = ''
    if [ -z "$DOCKER_HOST" -a -n "$XDG_RUNTIME_DIR" ]; then
      export DOCKER_HOST="unix://$XDG_RUNTIME_DIR/podman/podman.sock"
    fi
  '';

  virtualisation.containers.storage.settings.storage = {
    driver = "overlay";
    graphroot = "/hdd/docker";
    runroot = "/run/containers/storage";
  };

  systemd.tmpfiles.rules = [
    "d /hdd/docker 0710 root root -"
  ];

  systemd.services.podman = {
    after = ["hdd.mount"];
    requires = ["hdd.mount"];
  };
  systemd.sockets.podman = {
    after = ["hdd.mount"];
    requires = ["hdd.mount"];
  };
}
