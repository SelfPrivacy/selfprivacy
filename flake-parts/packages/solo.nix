{ lib, pkgs, ... }:

pkgs.stdenv.mkDerivation {
  pname = "solo";
  version = "unstable-2026-12-02";

  src = pkgs.fetchzip {
    url = "https://git.selfprivacy.org/nhnn/solo/archive/b8f8c4e568c5abfca1f9825cdc7fd7a4543527b2.tar.gz";
    hash = "sha256-+Xb5D0a4CO43TanGI7ySmtf1HOAj9Xh2Q1dEHed/bUc=";
  };

  nativeBuildInputs = with pkgs; [
    binutils
    python3
  ];

  dontConfigure = true;
  dontFixup = true;

  buildPhase = ''
    runHook preBuild
    python3 ./build -j "$NIX_BUILD_CORES" solo
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 solo "$out/bin/solo"
    install -Dm644 dev/solo_pack.py "$out/libexec/solo/solo_pack.py"

    licenses="$out/share/licenses/solo"
    install -Dm644 LICENSE "$licenses/LICENSE"
    install -Dm644 ext/musl/COPYRIGHT "$licenses/musl-COPYRIGHT"
    for component in libcxx libcxxabi libunwind compiler-rt; do
      install -Dm644 "ext/llvm/$component/LICENSE.TXT" "$licenses/$component-LICENSE.TXT"
    done
    runHook postInstall
  '';

  meta = {
    description = "Static ELF launcher with a userspace shared library loader";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "solo";
  };
}
