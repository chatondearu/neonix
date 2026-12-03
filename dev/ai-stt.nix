{
  pkgs,
  lib,
  ...
}: let
  parakeetAsr = pkgs.parakeet-asr;
  whisperCpp = pkgs.whisper-cpp.override {cudaSupport = true;};
  dictationPtt = pkgs.callPackage ../pkgs/dictation-ptt/default.nix {};
in {
  environment.systemPackages = [parakeetAsr whisperCpp];

  systemd.services.whisper-cpp-asr = {
    description = "whisper.cpp CUDA STT (localhost)";
    after = ["network.target" "whisper-cpp-models.service"];
    requires = ["whisper-cpp-models.service"];
    wantedBy = ["multi-user.target"];
    serviceConfig = {
      Type = "simple";
      User = "chaton";
      Group = "users";
      ExecStart = "${whisperCpp}/bin/whisper-server --host 127.0.0.1 --port 10311 -m /hdd/whisper/ggml-large-v3-turbo.bin -l fr";
      Restart = "on-failure";
      RestartSec = 5;
      WorkingDirectory = "/hdd/whisper";
      PrivateTmp = true;
      IPAddressDeny = "any";
      IPAddressAllow = ["localhost" "127.0.0.1" "::1"];
    };
  };

  systemd.services.whisper-cpp-models = {
    description = "Download whisper.cpp models";
    after = ["network.target"];
    wantedBy = ["multi-user.target"];
    before = ["whisper-cpp-asr.service"];
    serviceConfig = {
      Type = "oneshot";
      User = "chaton";
      Group = "users";
    };
    script = ''
      mkdir -p /hdd/whisper
      cd /hdd/whisper

      if [ ! -f "ggml-large-v3-turbo.bin" ]; then
        ${pkgs.curl}/bin/curl -L -o ggml-large-v3-turbo.bin "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo.bin"
      fi

      # Small model remains on disk; PTT does not start whisper-stream (ADR-007).
      if [ ! -f "ggml-small.bin" ]; then
        ${pkgs.curl}/bin/curl -L -o ggml-small.bin "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small.bin"
      fi
    '';
  };

  # Needed so dictation-ptt-keys can grab keyboards and re-emit via /dev/uinput
  # (swallows the PTT key so it does not insert a glyph in the focused app).
  hardware.uinput.enable = true;

  # Evdev keyboard PTT (real hold/release). User must be in group `input` (already).
  # WantedBy graphical-session only: default.target + After=graphical-session
  # creates an ordering cycle with maid-activation.
  systemd.user.services.dictation-ptt-keys = {
    description = "dictation-ptt keyboard PTT (evdev)";
    wantedBy = ["graphical-session.target"];
    partOf = ["graphical-session.target"];
    unitConfig.ConditionUser = "!dms-greeter";
    serviceConfig = {
      Type = "simple";
      ExecStart = "${dictationPtt}/bin/dictation-ptt-keys";
      Restart = "on-failure";
      RestartSec = 2;
    };
  };
}
