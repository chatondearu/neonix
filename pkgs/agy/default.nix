{
  lib,
  stdenvNoCC,
  fetchurl,
  makeBinaryWrapper,
}: let
  sourcesJson = lib.importJSON ./sources.json;
in
  stdenvNoCC.mkDerivation (finalAttrs: {
    pname = "agy";
    version = sourcesJson.version;

    # Official Linux CLI binary from GitHub releases.
    src = fetchurl {
      url = "https://github.com/google-antigravity/antigravity-cli/releases/download/${finalAttrs.version}/agy_cli_linux_x64.tar.gz";
      hash = sourcesJson.hash;
    };

    nativeBuildInputs = [
      makeBinaryWrapper
    ];

    dontUnpack = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall

      mkdir -p $out/bin
      tar -xzf $src -C $out/bin
      chmod +x $out/bin/antigravity

      # Tarball ships `antigravity`; PATH name is `agy`.
      # Prebuilt ELF: use makeBinaryWrapper (wrapProgram breaks native binaries).
      # shortcut: host /lib64 ld-linux; add autoPatchelf if a non-FHS host cannot exec agy
      mv $out/bin/antigravity $out/bin/.agy-unwrapped
      makeBinaryWrapper $out/bin/.agy-unwrapped $out/bin/agy

      runHook postInstall
    '';

    updateScript = ./update.sh;

    meta = with lib; {
      description = "Google Antigravity CLI";
      homepage = "https://github.com/google-antigravity/antigravity-cli";
      license = licenses.unfree;
      maintainers = with maintainers; [chatondearu];
      sourceProvenance = with sourceTypes; [binaryNativeCode];
      platforms = ["x86_64-linux"];
      mainProgram = "agy";
    };
  })
