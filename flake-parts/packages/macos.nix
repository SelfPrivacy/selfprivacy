{ pkgs, sp, ... }:
let
  # sandbox-exec cannot run as the Darwin Nix build user. Only disable
  # SwiftPM's nested manifest sandbox for xcodebuild in this derivation.
  xcrun = pkgs.writeShellScriptBin "xcrun" ''
    if [[ "$1" == xcodebuild ]]; then
      shift
      exec /usr/bin/xcrun xcodebuild -IDEPackageSupportDisableManifestSandbox=YES "$@"
    fi
    exec /usr/bin/xcrun "$@"
  '';
in
pkgs.stdenvNoCC.mkDerivation {
  name = "${sp.applicationMetadata.name}-macos";
  version = sp.applicationMetadata.version;
  src = sp.projectFiles;

  meta = {
    platforms = [ "aarch64-darwin" ];
  };

  nativeBuildInputs = sp.buildTools;

  phases = [
    "buildPhase"
    "installPhase"
  ];

  buildPhase = ''
    export HOME="$NIX_BUILD_TOP"
    export CFFIXED_USER_HOME="$HOME" TMPDIR="$HOME"
    export XDG_CONFIG_HOME="$HOME/.config"
    export PUB_CACHE="$HOME/pubcache"
    export FLUTTER_ROOT="${sp.ourFlutter}"
    export LANG="en_US.UTF-8"

    export DEVELOPER_DIR="${sp.ourXcode}/Contents/Developer"
    export PATH="${xcrun}/bin:$DEVELOPER_DIR/usr/bin:$PATH"

    export FLUTTER_BUILD_DIRECTORY="$HOME/deriveddata"
    export FLUTTER_NO_ANALYTICS="1"
    export CI="true"

    mkdir $HOME/builddir $PUB_CACHE
    lndir -silent ${sp.flutterDeps}/pubcache $PUB_CACHE
    lndir -silent $src $HOME/builddir
    rm -rf $HOME/builddir/{macos,build,pubspec.{lock,yaml}}
    cp -r ${sp.flutterDeps}/pubspec.{lock,yaml} $HOME/builddir/
    cp -r $src/macos $HOME/builddir/
    chmod -R a+w $HOME/builddir/macos

    pushd $HOME/builddir
    flutter config --no-analytics
    flutter config --enable-macos-desktop
    flutter pub get --offline --enforce-lockfile

    mkdir macos/scripts
    install -m755 ${sp.darwinLipoScript} macos/scripts/lipo
    patch -p1 < ${sp.macosLipoPatch}
    # SwiftPM prepares the framework before the Xcode build phases run.
    substituteInPlace macos/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme \
      --replace-fail 'scriptText = "&quot;$FLUTTER_ROOT&quot;/packages/flutter_tools/bin/macos_assemble.sh prepare' \
                     'scriptText = "export PATH=&quot;$PROJECT_DIR/scripts:$PATH&quot;&#10;&quot;$FLUTTER_ROOT&quot;/packages/flutter_tools/bin/macos_assemble.sh prepare'

    # Build without signing (thus, without relying on /usr/bin/codesign)
    cat >> macos/Runner/Configs/Release.xcconfig << EOF
    CODE_SIGNING_ALLOWED=NO
    CODE_SIGNING_REQUIRED=NO
    CODE_SIGN_IDENTITY=
    AD_HOC_CODE_SIGNING_ALLOWED=NO
    EOF

    flutter build macos --release --no-pub
    popd
  '';

  installPhase = ''
    mkdir -p $out

    cp -r $HOME/builddir/build/macos/Build/Products/Release/*.app $out/
  '';
}
