{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  zlib,
}: let
  sourcesJson = lib.importJSON ./sources.json;
in
  stdenv.mkDerivation (finalAttrs: {
    pname = "cursor-cli";
    version = sourcesJson.version;

    # Vendor unified Grok Build CLI (agent-host). Not nixpkgs grok-cli
    # (superagent 0.0.33) and not downloads.cursor.com lab tarballs.
    # Feed: https://x.ai/cli/unified (install.sh / cursor-agent --channel grok).
    src = fetchurl {
      url = "https://x.ai/cli/unified/agent-host-${finalAttrs.version}-linux-x86_64";
      hash = sourcesJson.hash;
      name = "agent-host-${finalAttrs.version}-linux-x86_64";
    };

    dontUnpack = true;

    buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
      zlib
      stdenv.cc.cc.lib
    ];

    nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [
      autoPatchelfHook
    ];

    installPhase = ''
      runHook preInstall

      mkdir -p $out/bin
      install -m 0755 $src $out/bin/agent-host
      ln -s agent-host $out/bin/grok
      ln -s agent-host $out/bin/cursor-agent
      ln -s agent-host $out/bin/agent

      runHook postInstall
    '';

    updateScript = ./update.sh;

    meta = with lib; {
      description = "Grok Build unified CLI (cursor-agent / grok)";
      homepage = "https://docs.grok.com/build/whats-new";
      license = licenses.unfree;
      maintainers = with maintainers; [chatondearu];
      sourceProvenance = with sourceTypes; [binaryNativeCode];
      platforms = ["x86_64-linux"];
      mainProgram = "cursor-agent";
    };
  })
