# Pinned Lichii (Switch / Switch 2 emulator), official release AppImage.
# No keys, firmware or games are shipped. The official build has web service
# (telemetry) and update check compiled in, with no known runtime switch.
# Bump with `bash pkgs/lichii/update.sh`, not with the in-app updater.
{
  lib,
  stdenv,
  fetchurl,
  appimageTools,
}: let
  sources = lib.importJSON ./sources.json;
  pname = "lichii";
  inherit (sources) version tag;
  appId = "io.github.zortos293.lichii";

  src = fetchurl {
    url = "https://github.com/zortos293/Lichii/releases/download/${tag}/lichii-linux-x86_64.AppImage";
    inherit (sources) hash;
  };

  contents = appimageTools.extract {inherit pname version src;};
in
  lib.throwIfNot (stdenv.hostPlatform.system == "x86_64-linux")
  "pkgs/lichii: only x86_64-linux is supported"
  (appimageTools.wrapType2 {
    inherit pname version src;

    extraInstallCommands = ''
      install -Dm444 ${contents}/${appId}.desktop -t $out/share/applications
      install -Dm444 ${contents}/${appId}.png -t $out/share/icons/hicolor/256x256/apps
    '';

    meta = {
      description = "Experimental Nintendo Switch and Switch 2 emulator";
      homepage = "https://github.com/zortos293/Lichii";
      license = lib.licenses.gpl3Plus;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
      platforms = ["x86_64-linux"];
      mainProgram = "lichii";
    };
  })
