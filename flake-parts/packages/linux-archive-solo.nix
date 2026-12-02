{
  linux-solo,
  pkgs,
  sp,
  ...
}:

pkgs.stdenvNoCC.mkDerivation {
  pname = "${sp.applicationMetadata.name}-archive-solo";
  version = sp.applicationMetadata.version;

  nativeBuildInputs = with pkgs; [
    gnutar
    xz
  ];

  dontUnpack = true;

  installPhase = ''
    runHook preInstall
    set -o pipefail
    mkdir -p "$out"

    tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner --mode='u+rwX' \
        -C ${linux-solo} -cf - . |
      xz --threads=1 --x86 --lzma2=preset=8 --stdout \
        > "$out/${sp.applicationMetadata.name}-${sp.applicationMetadata.version}-solo-x86_64.tar.xz"
    runHook postInstall
  '';

  meta.platforms = [ "x86_64-linux" ];
}
