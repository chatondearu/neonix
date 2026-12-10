{
  lib,
  stdenv,
  fetchurl,
  makeBinaryWrapper,
  autoPatchelfHook,
  zstd,
}: let
  sourcesJson = lib.importJSON ./sources.json;
in
  stdenv.mkDerivation (finalAttrs: {
    pname = "grok-cli";
    version = sourcesJson.version;

    src = fetchurl {
      url = "https://x.ai/cli/unified/agent-host-${finalAttrs.version}-linux-x86_64.zst";
      hash = sourcesJson.hash;
    };

    nativeBuildInputs = [
      autoPatchelfHook
      makeBinaryWrapper
      zstd
    ];

    dontUnpack = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall

      mkdir -p $out/bin
      unzstd -q $src -o $out/bin/.grok-unwrapped
      chmod +x $out/bin/.grok-unwrapped

      # Same binary, three names (official unified installer layout without gork).
      makeBinaryWrapper $out/bin/.grok-unwrapped $out/bin/grok
      makeBinaryWrapper $out/bin/.grok-unwrapped $out/bin/agent
      makeBinaryWrapper $out/bin/.grok-unwrapped $out/bin/cursor-agent

      runHook postInstall
    '';

    updateScript = ./update.sh;

    meta = with lib; {
      description = "Grok Build unified CLI (formerly Cursor agent)";
      homepage = "https://docs.grok.com/build/whats-new";
      license = licenses.unfree;
      maintainers = with maintainers; [chatondearu];
      sourceProvenance = with sourceTypes; [binaryNativeCode];
      platforms = ["x86_64-linux"];
      mainProgram = "grok";
    };
  })
