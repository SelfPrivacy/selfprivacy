{
  lib,
  pkgs,
  solo,
  sp,
  ...
}:

let
  # runner has no Nix RPATH after repackaging.
  runtimeLibraryPath = lib.makeLibraryPath (
    with pkgs;
    [
      at-spi2-core
      cairo
      fontconfig
      gdk-pixbuf
      glib
      gtk3
      harfbuzz
      libepoxy
      libsecret
      pango
      stdenv.cc.cc
      stdenv.cc.cc.libgcc
    ]
  );
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "${sp.applicationMetadata.name}-solo";
  version = sp.applicationMetadata.version;

  nativeBuildInputs = with pkgs; [
    binutils
    patchelf
    pax-utils
    python3
  ];

  dontUnpack = true;
  # strip and patchelf must not touch the appended payload after packing.
  dontFixup = true;

  installPhase = ''
    runHook preInstall

    python3 ${../../ci/solo/pack.py} \
      --guest ${sp.applicationGeneric}/selfprivacy \
      --stub ${solo}/bin/solo \
      --packer ${solo}/libexec/solo/solo_pack.py \
      --library-path ${lib.escapeShellArg runtimeLibraryPath} \
      --glvnd-dir ${lib.getLib pkgs.libglvnd}/lib \
      --store-dir ${builtins.storeDir} \
      --output "$out/selfprivacy"

    # Flutter's Linux embedder opens these resources by filesystem path.
    cp -r ${sp.applicationGeneric}/data "$out/"
    install -Dm644 ${sp.applicationGeneric}/lib/libapp.so "$out/lib/libapp.so"
    install -Dm644 ${../../LICENSE} "$out/share/licenses/selfprivacy/LICENSE"
    cp -r ${solo}/share/licenses/solo "$out/share/licenses/"
    mkdir "$out/bin"
    ln -s ../selfprivacy "$out/bin/selfprivacy"

    runHook postInstall
  '';

  meta = {
    description = "Experimental SelfPrivacy bundle with the SoLo launcher";
    mainProgram = "selfprivacy";
    platforms = [ "x86_64-linux" ];
  };
}
