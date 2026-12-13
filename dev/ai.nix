{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  huggingfaceCache = "/hdd/huggingface";
  # Build / runtime cost notes (see pkgs/packaging.md):
  # - llama-cpp CUDA: see dev/ai-llama.nix (optional, slow compile)
  # - llama-swap / ollama / opencode: prebuilt, fast
  # - wyoming.piper (useCUDA): moderate; voice model download at runtime
  # - wyoming.openwakeword: light
in {
  imports = [
    ../pkgs/overrides.nix
    ./ai-llama.nix
    ./ai-stt.nix
    inputs.neomind.nixosModules.neomind
  ];

  environment.systemPackages = with pkgs; [
    (callPackage ../pkgs/opencode/default.nix {})
    (callPackage ../pkgs/agy/default.nix {})
    (callPackage ../pkgs/claude-code/default.nix {})
    (callPackage ../pkgs/grok-cli/default.nix {})
    (callPackage ../pkgs/OpenAgentsControl/default.nix {})
    (callPackage ../pkgs/dictation-ptt/default.nix {})
    (callPackage ../pkgs/fluffmind/default.nix {})
  ];

  # Official live daemon: systemd neomind (User=chaton). After switch, stop
  # ~/.local/share/neomind/run-live.sh so only one daemon remains.
  # identity paths omitted → $HOME/.local/share/neomind/{memory,agent.key,ask.sock}
  # installKind defaults to nix_desktop (module).
  services.neomind = {
    enable = true;
    user = "chaton";
    agent = "neo-nix";
    model = "nemotron-3.5-bolt:e4b-q4";
    modelUrl = "http://127.0.0.1:9292/v1";
    # agenix file is LLAMA_SWAP_API_KEY=; remap below. No second secret.
    environmentFile = config.age.secrets.llama-swap-api-key.path;
  };

  # Same mapping as run-live.sh: EnvironmentFile loads LLAMA_SWAP_API_KEY.
  # Default systemd PATH is too small for host cdamux (neomind status → cdamux on).
  systemd.services.neomind.path = [config.system.path];
  # PrivateTmp would hide /tmp/tmux-1000 from cdamux orch ls.
  systemd.services.neomind.serviceConfig.PrivateTmp = lib.mkForce false;
  # Module has no services.neomind.channel; status reads NEOMIND_CHANNEL (default prod).
  systemd.services.neomind.environment.NEOMIND_CHANNEL = "canary";
  systemd.services.neomind.environment.CDAMUX_HOME = "/home/chaton/.local/state/cdamux";
  # ProtectHome remounts /home ro; cdamux must write this home; switch to
  # services.neomind.cdamuxHome after nix flake update neomind.
  # Locked neomind has no ReadWritePaths; list the unit's writable dirs too
  # (serviceConfig lists do not always concat with a later module).
  systemd.services.neomind.serviceConfig.ReadWritePaths = [
    "/home/chaton/.local/share/neomind"
    "/home/chaton/.cache/nix"
    "/home/chaton/.local/state/cdamux"
  ];
  systemd.services.neomind.serviceConfig.ExecStart = lib.mkForce "${pkgs.writeShellScript "neomind-run" ''
    export NEOMIND_MODEL_KEY="''${LLAMA_SWAP_API_KEY:?}"
    exec ${config.services.neomind.package}/bin/neomind run
  ''}";

  users.users.chaton.maid = {
    file.xdg_config."opencode/opencode.json".source = "{{home}}/etc/nixos/dev/opencode/opencode.json";
  };

  environment.sessionVariables = {
    HF_HOME = huggingfaceCache;
    HF_HUB_CACHE = "${huggingfaceCache}/hub";
  };

  # services.ollama = {
  #   enable = true;
  #   package = pkgs.ollama;
  #   host = "0.0.0.0";
  #   openFirewall = true;
  #   environmentVariables.OLLAMA_KEEP_ALIVE = "1h";
  # };

  services.wyoming.piper.servers.yoda = {
    enable = true;
    voice = "en-us-ryan-high";
    uri = "tcp://127.0.0.1:10200";
    useCUDA = true;
  };

  services.wyoming.openwakeword = {
    enable = true;
    uri = "tcp://127.0.0.1:10400";
  };

  networking.firewall.allowedTCPPorts = [
    # 11434 # Ollama
    61337
  ];
}
