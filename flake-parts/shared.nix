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
        # nixpkgs derives the root package's language version from the lockfile,
        # whose SDK constraint includes dependencies. Match pub's use of pubspec.yaml.
        flutterParsedLockfile = lib.recursiveUpdate (toNixFromYAML flutterLockfile) {
          sdks.dart = applicationMetadata.environment.sdk;
        };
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
        ourJava = pkgs.openjdk21_headless;
        ourXcode = pkgs.darwin.xcode_27_2;
        ourFlutter =
          let
            base = lib.importJSON (pkgs.path + "/pkgs/development/compilers/flutter/versions/3_50/data.json");
          in
          pkgs.flutterPackages.wrapFlutter (
            pkgs.flutterPackages.mkFlutter {
              inherit (base) channel;
              inherit (pkgs.flutter350.unwrapped) patches;
              version = "3.50.4";
              engineVersion = "9cd60c2018612c4602571f959abc20236181c996";
              flutterHash = "sha256-eZiy72iDqFSBcJiEFHcUBytmeX9X2N0htAAPVB11iZY=";
              dartVersion = "3.14.4";
              dartHash = {
                x86_64-linux = "sha256-GC9nSbHoxePde+++1THg75m2P2iAtMq6mfZxm1A9UHA=";
                aarch64-linux = "sha256-vky3z9zWkC5HDOlkreF0GUpvW73/bqtPw/4WM0MIjkA=";
                aarch64-darwin = "sha256-j5CtpK3SD9itzMxWVbafgDRCnegk9WYQ2dwSk/8yL1E=";
              };
              pubspecLock = lib.recursiveUpdate base.pubspecLock {
                packages.dds = {
                  version = "6.0.0";
                  description.sha256 = "0e2bc0a9f304b0531ba8ddc65ff16da9e833cd42e03d97a7b13d79ebc3f1a716";
                };
                packages.devtools_shared = {
                  version = "15.0.0";
                  description.sha256 = "9278d5fa946a0fb8fa5cbf938c71827d05fd8ef856db3c77fb06f689a7bf0369";
                };
                packages.dwds = {
                  version = "28.0.0";
                  description.sha256 = "65db71042fc618745d17adb197325537db5e935905bb68382a310f699276820d";
                };
                packages.sse = {
                  version = "5.0.0";
                  description.sha256 = "3f5651aa788a13011ad96220566fa8ca73e5075909b571f740ffe3f8b2bb0132";
                };
                packages.unified_analytics = {
                  version = "8.4.0";
                  description.sha256 = "4013958a461aafcd9b80baf96b85e1537ae10991a05e7b05f34e4bee6202dfb0";
                };
              };
              artifactHashes = {
                android.aarch64-darwin = "sha256-iP+nC+1CjQ4nCrQipFPKFDceZ9/uyCRuulAcOdPFlBM=";
                android.aarch64-linux = "sha256-c8uUNJAgVjrB0TdMsOXsuhhoRzX8hC8xRjGS2FI/Nfc=";
                android.x86_64-linux = "sha256-c8uUNJAgVjrB0TdMsOXsuhhoRzX8hC8xRjGS2FI/Nfc=";
                ios.aarch64-darwin = "sha256-QbjxEdu+ziHrXDHxSycSOY9gQyQB5C++OzmuBBFij8M=";
                linux.aarch64-linux = "sha256-08rkxN+hX58P5qLL8+G+4kk8z9J/hHfP6SsRzi/GyVI=";
                linux.aarch64-darwin = "sha256-08rkxN+hX58P5qLL8+G+4kk8z9J/hHfP6SsRzi/GyVI=";
                linux.x86_64-linux = "sha256-6W6cEy5l7B7duJqZxPiR3K2Ud83TURgUIOA3vH2U8G8=";
                macos.aarch64-darwin = "sha256-6wi+8izR1WRUcdEybEb+jpB6XikOlZTkxezS1cVN6JU=";
                universal.aarch64-darwin = "sha256-J04M0TXKH8ug+PAjhXTpf/IZ7l/+vYt2HAuuReYMaTI=";
                universal.aarch64-linux = "sha256-hDueRiSsfsIYyJmI45Js7K0cGQ7QtGZye1+uhshixvA=";
                universal.x86_64-linux = "sha256-P63vcpBgftiR7pLE/zrBt6/lCeR7VAB3QQWr0axNNF0=";
                web = lib.genAttrs [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ] (
                  _: "sha256-vfzlB/R5XtcmzC3ix2tAEuvKlea3QVzXhWvTiQ0wE+0="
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
          ourGradleWrapped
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

        ourGradle = pkgs.gradle-packages.mkGradle {
          version = "9.5.0";
          hash = "sha256-VTx49Q2vzVTWW5pERkkFeFdGnt+DZDE4lpVghTbWt0Y=";
          defaultJava = ourJava;
        };

        ourGradleWrapped = ourGradle.passthru.wrapped;
      };
    };
}
