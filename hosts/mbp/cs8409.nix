# Out-of-tree CS8409 codec from davidjo/snd_hda_macbookpro.
# depmod searches updates/ before the in-tree kernel/ tree, so this .ko
# is the one modprobe binds. The in-tree module stays on disk.
{
  stdenv,
  lib,
  fetchFromGitHub,
  kernel,
  kernelModuleMakeFlags,
}:
stdenv.mkDerivation {
  pname = "snd-hda-macbookpro";
  version = "1931615d723899f64b352e9e7ed2368c21c49728-${kernel.modDirVersion}";

  src = fetchFromGitHub {
    owner = "davidjo";
    repo = "snd_hda_macbookpro";
    rev = "1931615d723899f64b352e9e7ed2368c21c49728";
    hash = "sha256-lpzhaw57AyWO/Kcwc7lhI7ZbW4l6WFYG0saWOjcRmPk=";
  };

  nativeBuildInputs = kernel.moduleBuildDependencies;

  hardeningDisable = ["pic" "format"];
  dontStrip = true;

  buildPhase = ''
    runHook preBuild
    mkdir -p build
    # head(1) on tar -t dies with SIGPIPE under the builder's pipefail.
    tar -xf ${kernel.src} -C build --strip-components=2 linux-${kernel.version}/sound/hda

    cp makefiles/Makefile build/hda/Makefile
    cp makefiles/Makefile_common build/hda/common/Makefile
    cp makefiles/Makefile_codecs build/hda/codecs/Makefile
    cp makefiles/Makefile_cirrus build/hda/codecs/cirrus/Makefile
    cp patch_cirrus/cirrus_apple.h \
      patch_cirrus/patch_cirrus_boot84.h \
      patch_cirrus/patch_cirrus_new84.h \
      patch_cirrus/patch_cirrus_real84.h \
      patch_cirrus/patch_cirrus_hda_generic_copy.h \
      patch_cirrus/patch_cirrus_real84_i2c.h \
      build/hda/codecs/cirrus/

    # Same diffs install.cirrus.driver.sh applies for kernel >= 6.17.
    patch -d build/hda -p1 < patch_cs8409.c.diff
    patch -d build/hda -p1 < patch_cs8409.h.diff

    flags=(
      ${lib.escapeShellArgs kernelModuleMakeFlags}
      "CFLAGS_MODULE=-DAPPLE_PINSENSE_FIXUP -DAPPLE_CODECS -DCONFIG_SND_HDA_RECONFIG=1 -Wno-unused-variable -Wno-unused-function"
    )
    make -C ${kernel.dev}/lib/modules/${kernel.modDirVersion}/build \
      "''${flags[@]}" \
      M="$PWD/build/hda" \
      modules
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    ko=build/hda/codecs/cirrus/snd-hda-codec-cs8409.ko
    if [ ! -f "$ko" ]; then
      echo "patched snd-hda-codec-cs8409.ko was not produced" >&2
      find build -name '*.ko' -print >&2
      exit 1
    fi
    # The Apple probe printk is added by patch_cs8409.c.diff.
    if ! strings "$ko" | grep -q "Primary cs8409"; then
      echo "snd-hda-codec-cs8409.ko is missing the Apple probe string" >&2
      exit 1
    fi
    install -D "$ko" \
      "$out/lib/modules/${kernel.modDirVersion}/updates/snd-hda-codec-cs8409.ko"
    runHook postInstall
  '';

  meta = {
    description = "Patched CS8409 HDA codec for MacBook Pro speakers";
    homepage = "https://github.com/davidjo/snd_hda_macbookpro";
    license = lib.licenses.gpl2Only;
    platforms = lib.platforms.linux;
  };
}
