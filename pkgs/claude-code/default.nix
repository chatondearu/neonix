{
  lib,
  stdenvNoCC,
  fetchurl,
  makeBinaryWrapper,
  zstd,
  procps,
  ripgrep,
  bubblewrap,
  socat,
}: let
  sourcesJson = lib.importJSON ./sources.json;
in
  stdenvNoCC.mkDerivation (finalAttrs: {
    pname = "claude-code";
    version = sourcesJson.version;

    src = fetchurl {
      url = "https://downloads.claude.ai/claude-code-releases/${finalAttrs.version}/linux-x64/claude.zst";
      hash = sourcesJson.hash;
    };

    nativeBuildInputs = [
      makeBinaryWrapper
      zstd
    ];

    dontUnpack = true;
    dontBuild = true;
    dontStrip = true;

    installPhase = ''
      runHook preInstall

      mkdir -p $out/bin
      unzstd -q $src -o $out/bin/.claude-unwrapped
      chmod +x $out/bin/.claude-unwrapped

      # Bun SEA: do not autoPatchelf (rewrites bytecode offsets).
      # shortcut: host nix-ld /lib64; add an ld wrapper if a host without nix-ld cannot exec claude
      makeBinaryWrapper $out/bin/.claude-unwrapped $out/bin/claude \
        --set DISABLE_AUTOUPDATER 1 \
        --set DISABLE_INSTALLATION_CHECKS 1 \
        --set USE_BUILTIN_RIPGREP 0 \
        --prefix PATH : ${lib.makeBinPath [procps ripgrep bubblewrap socat]}

      runHook postInstall
    '';

    updateScript = ./update.sh;

    meta = with lib; {
      description = "Anthropic Claude Code CLI";
      homepage = "https://code.claude.com/docs/en/setup";
      license = licenses.unfree;
      maintainers = with maintainers; [chatondearu];
      sourceProvenance = with sourceTypes; [binaryNativeCode];
      platforms = ["x86_64-linux"];
      mainProgram = "claude";
    };
  })
