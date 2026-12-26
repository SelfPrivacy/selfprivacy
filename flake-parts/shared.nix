{ ... }:
{
  perSystem =
    {
      self',
      pkgs,
      lib,
      system,
      ...
    }:
    {
      _module.args.sp = rec {
        # What actually is needed to be passed during the build
        projectFiles = lib.fileset.toSource {
          root = ../.;
          fileset = lib.fileset.unions [
            ../android
            ../assets
            ../ios
            ../lib
            ../linux
            ../macos
            ../pubspec.lock
            ../pubspec.yaml
            ../nfpm.yaml
            ../selfprivacy.desktop
            ../selfprivacy.metainfo.xml
            ../test
            ../tool/widgetbook
            ../brand_icons.json
          ];
        };

        # Project named files and metadata
        applicationNix = self'.packages.linux-nix;
        applicationGeneric = self'.packages.linux-generic;
        applicationPortable = self'.packages.linux-portable;
        applicationMetadata = toNixFromYAML ../pubspec.yaml;

        buildroot = self'.packages.linux-buildroot;
        buildrootDeps = self'.packages.linux-buildroot-deps;
        buildrootPixiPack = pkgs.stdenvNoCC.mkDerivation {
          name = "pixi-pack";

          src = pkgs.fetchurl {
            url = "https://github.com/Quantco/pixi-pack/releases/download/v0.7.8/pixi-pack-x86_64-unknown-linux-musl";
            hash = "sha256-Wr0lJo/nJfeX5FkpwALYQ+eErrBubpve2Xbb8h7qxHA=";
          };

          phases = [ "installPhase" ];

          installPhase = ''
            mkdir -p $out/bin

            cp $src $out/bin/pixi-pack
            chmod a+x $out/bin/pixi-pack
          '';
        };
        buildrootPixiUnpack = pkgs.stdenvNoCC.mkDerivation {
          name = "pixi-unpack";

          src = pkgs.fetchurl {
            url = "https://github.com/Quantco/pixi-pack/releases/download/v0.7.8/pixi-unpack-x86_64-unknown-linux-musl";
            hash = "sha256-S+a9Ur1VYwIgXW1wdQrb23+4ctamX0iY6CU7itB5lWA=";
          };

          phases = [ "installPhase" ];

          installPhase = ''
            mkdir -p $out/bin

            cp $src $out/bin/pixi-unpack
            chmod a+x $out/bin/pixi-unpack
          '';
        };
        buildrootPixiFiles = lib.fileset.toSource {
          root = ../ci/.;
          fileset = lib.fileset.unions [
            ../ci/pixi.toml
            ../ci/pixi.lock
            ../ci/setup.sh
          ];
        };
        buildrootPixiLockfile = ../ci/pixi.lock;

        flutterDeps = self'.packages.flutter-deps;
        flutterPubspec = ../pubspec.yaml;
        flutterLockfile = ../pubspec.lock;
        flutterParsedLockfile = toNixFromYAML flutterLockfile;
        flutterGitHashes = {
          sp_vcr = "sha256-l8BaLMCr+w1daAsbAcyfyTkJ0azkQAJtCZZT3PqWaLQ=";
        };

        androidGradleDeps = self'.packages.android-gradle-deps;

        flatpakManifestFile = ../ci/flatpak/flatpak-nix.yml;
        flatpakSDK = self'.packages.linux-flatpak-sdk;

        desktopFile = ../selfprivacy.desktop;
        appstreamFile = ../selfprivacy.metainfo.xml;
        iconPNGFile = ../assets/images/icon/logo_512.png;
        iconSVGFile = ../assets/images/icon/logo.svg;

        # `nix run` applications
        runnables = [
          "widgetbook"
          "generate-widgetbook"
          "test-widgetbook"
          "test-flutter"
          "record-vcr"
          "analyze-flutter"
          "scan-sonarqube"
          "pubspec-deps-json"

          "build-ios"
          "sign-ios"
          "deploy-ios"

          "deploy-android-google"

          # "sign-android"
          # "sign-macos"

          # "deploy-macos"
        ];

        # Named dependencies
        ourJava = pkgs.openjdk17_headless;
        ourXcode = pkgs.darwin.xcode_27_2;
        # nixpkgs 26.11 has 3.47.4. Only dds and devtools_shared changed in
        # the Flutter tool lockfile between that release and 3.47.9.
        ourFlutter =
          let
            base = lib.importJSON (pkgs.path + "/pkgs/development/compilers/flutter/versions/3_47/data.json");
          in
          pkgs.flutterPackages.wrapFlutter (
            pkgs.flutterPackages.mkFlutter {
              inherit (base) channel;
              inherit (pkgs.flutter347.unwrapped) patches;
              version = "3.47.9";
              engineVersion = "89c39edfdfae2949f6806e4a315c0c08522238b7";
              flutterHash = "sha256-JBauGMdb1lmply2yAekkeonIX7+duVFixiHEREg+EG8=";
              dartVersion = "3.13.7";
              dartHash = {
                x86_64-linux = "sha256-65mu0mbvvLYVxq4hwS9Sz+k1ufIIvMxf6n9kwh6Gcik=";
                aarch64-linux = "sha256-iHy7djvEodbz18NKbqCPDwUhGAer+YwG1uQmOQfMrBo=";
                aarch64-darwin = "sha256-n5cu4eETnLT4RfNcfHe+8mndLscnsjn7F6Lry2bQ+y8=";
              };
              pubspecLock = lib.recursiveUpdate base.pubspecLock {
                packages.dds = {
                  version = "5.4.0";
                  description.sha256 = "f8e875dcd7b5e5073a7bfe54095144c70487f18e2f8e47fa51c09dd67eccfb0c";
                };
                packages.devtools_shared = {
                  version = "13.1.0";
                  description.sha256 = "13df2c17d5f21dd7c92d08145386d45e1153364c04e531e994afb0ee7b67554b";
                };
              };
              artifactHashes = {
                android.aarch64-darwin = "sha256-qfXiKzuI5g2/5FA5L4g9IGxm5qFLcfkLt21ZkeVFfQY=";
                android.aarch64-linux = "sha256-/c6sB60g+84ReArjuHR6/c514dzc4UHJhpvbAeX3E1c=";
                android.x86_64-linux = "sha256-/c6sB60g+84ReArjuHR6/c514dzc4UHJhpvbAeX3E1c=";
                ios.aarch64-darwin = "sha256-vR46/GLZHIJI59MqHkksRkMoPhWGiTZdXA5bN0+CB1g=";
                linux.aarch64-linux = "sha256-VPtSLsMJe55gokxBOTsiAjbCA4a/d4Zrx/DSuBnXfDY=";
                linux.aarch64-darwin = "sha256-VPtSLsMJe55gokxBOTsiAjbCA4a/d4Zrx/DSuBnXfDY=";
                linux.x86_64-linux = "sha256-Zv772L5KvosN3HVc8VSC6JF6+7b46QaKbETddtt6krg=";
                macos.aarch64-darwin = "sha256-yruoaCNIKgN/DVwyt1pG105yqhDTBEzK2XnjxQUx5Xk=";
                universal.aarch64-darwin = "sha256-8pMwMLn0dlI7gLOxvWn0sz0kwoR91Oj9KfsjzfIZjlk=";
                universal.aarch64-linux = "sha256-y1TDnNELwBJuo7BcxWfZw0h7q15XHQcESrbm/FEt/Ss=";
                universal.x86_64-linux = "sha256-W0gnbSYZCHIHEVuL+AdOoAqcl4SJnFiB6AYQgjvk3s8=";
                web = lib.genAttrs [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ] (
                  _: "sha256-lVVYFRLp5dC+pbyqGfrevM4/nLebVdPWougr64AS26I="
                );
              };
            }
          );
        ourAndroidSDK = pkgs.androidenv.composeAndroidPackages {
          platformToolsVersion = "37.0.3";
          buildToolsVersions = [
            "36.0.0"
            "35.0.0"
          ];
          platformVersions = [
            "36"
            "35"
            "34"
          ];
          includeNDK = true;
          ndkVersions = [ "28.2.13676358" ];
          cmakeVersions = [ "3.22.1" ];

          # includeEmulator = true;
          # includeSystemImages = true;
          # systemImageTypes = [ "google_apis_playstore" ];
          # abiVersions = [ "x86_64" ];
        };

        # Dependency groups
        buildTools =
          with pkgs;
          [
            ourFlutter
            ourFlutter.dart
            util-linux
            findutils
            gnugrep
            coreutils
            curl
            bash
            git
            cacert
            unzip
            which
            xz
            lndir

          ]
          ++ lib.optionals stdenvNoCC.hostPlatform.isLinux [

            clang
            cmake
            ninja
            pkg-config
            libsecret
          ]
          ++ lib.optionals stdenvNoCC.hostPlatform.isDarwin [
            ruby
            rsync
            darwin.DarwinTools
            darwin.sigtool
            xcbuild
          ];

        androidBuildTools = with pkgs; [
          ourAndroidSDK.androidsdk
          ourJava
          ourGradle8145Wrapped
        ];

        buildLibs =
          with pkgs;
          [ ]
          ++
            lib.optionals stdenvNoCC.hostPlatform.isLinux

              [
                gtk3
                glib
                util-linux
                libselinux
                libsepol
                libthai
                libdatrie
                libxdmcp
                libxtst
                libxkbcommon
                dbus
                at-spi2-core
                libsecret
                jsoncpp
                libx11
                libepoxy
                libgcrypt
                libgpg-error
                wayland
                patchelf
                wrapGAppsHook3
                autoPatchelfHook
                xdg-user-dirs
              ]
          ++ lib.optionals stdenvNoCC.hostPlatform.isDarwin [ ];

        signTools = with pkgs; [
          ourJava
          apksigner
          fastlane
        ];

        deployTools = with pkgs; [
          fastlane
          coreutils
        ];

        fdroidTools = with pkgs; [ fdroidserver ];

        analyzeTools = [
          ourFlutter
          ourFlutter.dart
        ];

        scannerTools = (with pkgs; [ sonar-scanner-cli ]) ++ analyzeTools;

        flatpakTools = with pkgs; [
          flatpak
          flatpak-builder
          ostree
          patchelf
          cacert
          appstream
        ];

        appimageTools = with pkgs; [
          appstream
          squashfsTools
          patchelf
          ourAppImageTool
          ourAppImageRuntime
          which
        ];

        archiveTools = with pkgs; [
          gnutar
          xz
          patchelf
        ];

        testTools = [
          ourFlutter
          ourFlutter.dart
        ];

        # Handy functions, variables, and utilities
        toNixFromYAML =
          path:
          lib.importJSON (
            pkgs.runCommand "yml2json" {
              nativeBuildInputs = [ pkgs.yq ];
              src = path;
            } "cat $src | yq . > $out"
          );
        toYAMLFromJSON =
          path:
          pkgs.runCommand "json2yml" {
            nativeBuildInputs = [ pkgs.yq ];
            src = path;
          } "yq -P $src > $out";

        shortSystem = builtins.head (lib.strings.splitString "-" system);

        ourAppImageTool = pkgs.appimageTools.wrapType2 {
          pname = "appimagetool";
          version = "1.9.1";

          src = pkgs.fetchurl {
            url = "https://github.com/AppImage/appimagetool/releases/download/1.9.1/appimagetool-x86_64.AppImage";
            hash = "sha256-7UzoTw2cr/ZvULzKb/bzWq5UzoE1QIs/ozq/w8s4TrA=";
          };
        };

        ourAppImageRuntime = pkgs.stdenvNoCC.mkDerivation rec {
          pname = "appimage-runtime";
          version = "20261019";

          src = pkgs.fetchurl {
            url = "https://github.com/AppImage/type2-runtime/releases/download/continuous/runtime-x86_64";
            hash = "sha256-YXqncxTVfIuOT66cPws1r3sw1VKctp6Y9k+SUQ7ZikY=";
          };

          phases = [
            "installPhase"
            "patchPhase"
          ];

          installPhase = ''
            mkdir -p $out/bin
            cp $src $out/bin/${pname}
            chmod +x $out/bin/${pname}
          '';
        };

        ourGradle8145 = pkgs.gradle-packages.mkGradle {
          version = "8.14.5";
          hash = "sha256-b3S2AUItbW/E4fmhq2Ui9kLC/cvBWuM+vTC6PXGY6FQ=";
          defaultJava = ourJava;
        };

        ourGradle8145Wrapped = ourGradle8145.passthru.wrapped;
      };
    };
}
