{
  lib,
  stdenv,
  requireFile,
  autoPatchelfHook,
  wrapGAppsHook3,
  webkitgtk_4_1,
  gtk3,
  libsoup_3,
  glib-networking,
}: let
  sourcesJson = lib.importJSON ./sources.json;
  inherit (sourcesJson) version;
in
  stdenv.mkDerivation {
    pname = "fluffmind";
    inherit version;

    # The release repo is private: the tarball is added to the store by hand,
    # so that no GitHub token ever reaches the store.
    src = requireFile {
      name = "fluffmind-linux-x64-desktop.tar.gz";
      inherit (sourcesJson) sha256;
      message = ''
        Add the Fluffmind ${version} desktop release tarball to the Nix store, then rebuild:

          gh release download v${version} --repo chatondearu/fluffmind -p fluffmind-linux-x64-desktop.tar.gz -D /tmp/fluffmind-${version}
          nix-store --add-fixed sha256 /tmp/fluffmind-${version}/fluffmind-linux-x64-desktop.tar.gz
      '';
    };

    # The archive holds bin/ and share/ at its top, with no single folder.
    sourceRoot = ".";

    nativeBuildInputs = [autoPatchelfHook wrapGAppsHook3];
    buildInputs = [webkitgtk_4_1 gtk3 libsoup_3 glib-networking stdenv.cc.cc.lib];

    dontBuild = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out
      cp -r bin share $out/
      # The archive's entry runs `fluffmind` from PATH; here it is this package's.
      substituteInPlace $out/share/applications/io.github.chatondearu.fluffmind.desktop \
        --replace-fail "Exec=fluffmind" "Exec=$out/bin/fluffmind"
      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck
      test "$($out/bin/fluffmind --version)" = "fluffmind ${version}"
      runHook postInstallCheck
    '';

    meta = with lib; {
      description = "Self-hostable, Git-backed notes app with a native desktop window";
      homepage = "https://github.com/chatondearu/fluffmind";
      license = licenses.mit;
      maintainers = with maintainers; [chatondearu];
      sourceProvenance = with sourceTypes; [binaryNativeCode];
      platforms = ["x86_64-linux"];
      mainProgram = "fluffmind";
    };
  }
