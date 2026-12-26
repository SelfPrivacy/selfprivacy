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

        # Shared Darwin plugins reference both engines. CocoaPods resolves the
        # other platform's spec even though Flutter supplies the active engine.
        setupCocoaPods =
          platform:
          let
            specs = {
              macos = {
                name = "Flutter";
                shard = "c/0/4";
                hash = "sha256-yvsW3fkZZt50LVlm2OxAZWGw+UX5xI3QsVnAvuTWpH8=";
              };
              ios = {
                name = "FlutterMacOS";
                shard = "4/2/c";
                hash = "sha256-ZtHXW/St5rlRw4fZtmRlaILWox9C1uytcKikBnj5z4g=";
              };
            };
            spec = specs.${platform};
            path = "${spec.name}/3.13.0/${spec.name}.podspec.json";
            podspec = pkgs.fetchurl {
              url = "https://cdn.cocoapods.org/Specs/${spec.shard}/${path}";
              inherit (spec) hash;
            };
          in
          ''
            repo="$HOME/.cocoapods/repos/local"
            git init -q "$repo"
            git -C "$repo" remote add origin "file://$repo"
            ${pkgs.coreutils}/bin/install -Dm644 ${podspec} "$repo/Specs/${path}"
            echo 'source "file://#{Dir.home}/.cocoapods/repos/local"' >> "${platform}/Podfile"
          '';

        cocoaMacosLipoPatch = ../ci/darwin/project.pbxproj.macos.patch;
        cocoaIosLipoPatch = ../ci/darwin/project.pbxproj.ios.patch;
        cocoaLipoScript = ../ci/darwin/lipo;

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
        # nixpkgs 26.11 ships 3.44.4. Reuse its Dart SDK, tool dependencies
        # and patches until flutter344 includes our patch release.
        ourFlutter =
          let
            base = lib.importJSON (pkgs.path + "/pkgs/development/compilers/flutter/versions/3_44/data.json");
          in
          pkgs.flutterPackages.wrapFlutter (
            pkgs.flutterPackages.mkFlutter {
              inherit (base)
                channel
                dartVersion
                dartHash
                pubspecLock
                ;
              inherit (pkgs.flutter344.unwrapped) patches;
              version = "3.44.9";
              engineVersion = "5a2a6a42cce67f965cf540fcecf616faca624aa1";
              flutterHash = "sha256-XLOyEkCUHSWR30hCsRnV5kZV+XdyFqvQUUDoGL/papk=";
              artifactHashes = {
                android.aarch64-darwin = "sha256-wPrcae3sB5XqC/Qd3jXDaaMstRYYQtseMCXIm1QIk3w=";
                android.x86_64-linux = "sha256-OaTSrKgldgpnW0MhmzzVZyIrSeAXOIiBjgvan0RLPzM=";
                ios.aarch64-darwin = "sha256-ASrBTIV7E9G61J3mKTlYunTQtuJoz9l91+uBSKgYC4o=";
                linux.aarch64-linux = "sha256-x+gVY1wtHo5ppVJp5Q0Bj147gjeCwVjwBFxKEicKKR0=";
                linux.aarch64-darwin = "sha256-x+gVY1wtHo5ppVJp5Q0Bj147gjeCwVjwBFxKEicKKR0=";
                linux.x86_64-linux = "sha256-WSEuT4l4E9NxduKl7PxcMHIS+bPdeio2r9dZ4kxSFnU=";
                macos.aarch64-darwin = "sha256-+JwIvB/bbWS8N9DYDtvorqkom2MIwSkgqdxvN/uHKao=";
                universal.aarch64-darwin = "sha256-wwyYss+FJHBgoyyc6o+2dCwM3H/F3ISncbpiEjM1uEY=";
                universal.aarch64-linux = "sha256-mgEckimQIZxsq5ZhS+OaRrUFVpAAi9HFj84LbVyPZ/Q=";
                universal.x86_64-linux = "sha256-oyueHEoGptZu5W6mA22SlYb+G20C0ITfBy5qg4BGpk4=";
                web = lib.genAttrs [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ] (
                  _: "sha256-iihWTghbJXWiGQqSV0qWu6bTdCFl0+KUZ8LfEMLfgXA="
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
            cocoapods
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
