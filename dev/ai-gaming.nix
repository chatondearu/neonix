# ai-gaming: stop local AI GPU services to free VRAM while gaming (PLAN-69).
# Manual: `ai-gaming on|off|status`. GameMode (`gamemoderun %command%`) calls on/off --auto.
{
  config,
  lib,
  pkgs,
  ...
}: let
  units =
    lib.optional config.neo.ai.llama.enable "llama-swap.service"
    ++ ["whisper-cpp-asr.service"];
  aiGaming = pkgs.writeShellApplication {
    name = "ai-gaming";
    runtimeInputs = [config.systemd.package pkgs.coreutils];
    text =
      ''
        export AI_GAMING_UNITS="${lib.concatStringsSep " " units}"
      ''
      + builtins.readFile ../scripts/ai/ai-gaming/ai-gaming.sh;
  };
in {
  environment.systemPackages = [aiGaming];

  # Let chaton start/stop only these units without sudo.
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      var units = ${builtins.toJSON units};
      var verbs = ["start", "stop", "restart"];
      if (action.id == "org.freedesktop.systemd1.manage-units" &&
          subject.user == "chaton" &&
          units.indexOf(action.lookup("unit")) >= 0 &&
          verbs.indexOf(action.lookup("verb")) >= 0) {
        return polkit.Result.YES;
      }
    });
  '';

  # gamemoded runs these as the user; absolute store path, PATH is not guaranteed.
  programs.gamemode.settings.custom = {
    start = "${aiGaming}/bin/ai-gaming on --auto";
    end = "${aiGaming}/bin/ai-gaming off --auto";
  };
}
