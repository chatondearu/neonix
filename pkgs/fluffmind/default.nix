{
  lib,
  stdenvNoCC,
  requireFile,
}: let
  sourcesJson = lib.importJSON ./sources.json;
  inherit (sourcesJson) version;
in
  stdenvNoCC.mkDerivation {
    pname = "fluffmind";
    inherit version;

    # The release repo is private: the tarball is added to the store by hand,
    # so that no GitHub token ever reaches the store.
    src = requireFile {
      name = "fluffmind-linux-x64.tar.gz";
      inherit (sourcesJson) sha256;
      message = ''
        Add the Fluffmind ${version} release tarball to the Nix store, then rebuild:

          gh release download v${version} --repo chatondearu/fluffmind -p fluffmind-linux-x64.tar.gz -D /tmp/fluffmind-${version}
          nix-store --add-fixed sha256 /tmp/fluffmind-${version}/fluffmind-linux-x64.tar.gz
      '';
    };

    # The archive holds the bare binary, with no top-level directory.
    sourceRoot = ".";

    # Static musl binary (SPA embedded): nothing to patchelf or link.
    dontBuild = true;
    dontStrip = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 fluffmind $out/bin/fluffmind
      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck
      test "$($out/bin/fluffmind --version)" = "fluffmind ${version}"
      runHook postInstallCheck
    '';

    meta = with lib; {
      description = "Self-hostable, Git-backed notes app in one binary";
      homepage = "https://github.com/chatondearu/fluffmind";
      license = licenses.mit;
      maintainers = with maintainers; [chatondearu];
      sourceProvenance = with sourceTypes; [binaryNativeCode];
      platforms = ["x86_64-linux"];
      mainProgram = "fluffmind";
    };
  }
