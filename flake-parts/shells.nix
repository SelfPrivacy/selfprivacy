{ ... }:

{
  perSystem =
    {
      self',
      pkgs,
      sp,
      ...
    }:
    let
      androidFlutter = sp.ourFlutter.override {
        flutter = sp.ourFlutter.unwrapped.override {
          flutterTools = sp.ourFlutter.unwrapped.tools.override (old: {
            patches = old.patches ++ [ ./flutter-prefer-java-home.patch ];
          });
        };
      };
    in
    {
      devShells = {
        default =
          if pkgs.stdenv.hostPlatform.system == "aarch64-linux" then
            self'.devShells.linux
          else
            (if pkgs.stdenvNoCC.isDarwin then pkgs.mkShellNoCC else pkgs.mkShell) {
              inputsFrom = [ self'.devShells.android ];
              buildInputs = sp.buildLibs;
              shellHook = pkgs.lib.optionalString pkgs.stdenvNoCC.isDarwin ''
                export LANG="en_US.UTF-8"
                export DEVELOPER_DIR="${sp.ourXcode}"
                export PATH="${sp.ourXcode}/Contents/Developer/usr/bin/:$PATH"
              '';
            };

        # Generic shells
        analyze = pkgs.mkShellNoCC { nativeBuildInputs = sp.analyzeTools; };

        scan = pkgs.mkShellNoCC { nativeBuildInputs = sp.scannerTools; };

        test = pkgs.mkShellNoCC { nativeBuildInputs = sp.testTools; };

        sign = pkgs.mkShellNoCC { nativeBuildInputs = sp.signTools; };

        fdroid = pkgs.mkShellNoCC { nativeBuildInputs = sp.fdroidTools; };

        # Linux shells
        linux = pkgs.mkShell {
          nativeBuildInputs = sp.buildTools;
          buildInputs = sp.buildLibs;

          shellHook = ''
            export FLUTTER_ROOT="${sp.ourFlutter}"
            export FLUTTER_NO_ANALYTICS="1"
            export CI="true"
          '';
        };

        linux-flatpak = pkgs.mkShell { nativeBuildInputs = sp.flatpakTools; };

        linux-appimage = pkgs.mkShellNoCC { nativeBuildInputs = sp.appimageTools; };

        # Android shells
        android = pkgs.mkShell {
          nativeBuildInputs =
            [ androidFlutter ] ++ pkgs.lib.remove sp.ourFlutter sp.buildTools ++ sp.androidBuildTools;

          shellHook = ''
            export FLUTTER_ROOT="${androidFlutter}"
            export FLUTTER_NO_ANALYTICS="1"
            export CI="true"
            export JAVA_HOME="${sp.ourJava.home}"
            export ANDROID_HOME="${sp.ourAndroidSDK.androidsdk}/libexec/android-sdk"
            export ANDROID_SDK_ROOT="${sp.ourAndroidSDK.androidsdk}/libexec/android-sdk"
            export ANDROID_NDK_HOME="${sp.ourAndroidSDK.androidsdk}/libexec/android-sdk/ndk"
            export GRADLE_OPTS="-Dorg.gradle.project.android.aapt2FromMavenOverride=${sp.ourAndroidSDK.androidsdk}/libexec/android-sdk/build-tools/36.0.0/aapt2"
          '';
        };

        # Darwin shells
        macos = pkgs.mkShellNoCC {
          nativeBuildInputs = sp.buildTools;

          shellHook = ''
            export FLUTTER_ROOT="${sp.ourFlutter}"
            export LANG="en_US.UTF-8"
            export FLUTTER_NO_ANALYTICS="1"
            export CI="true"

            export DEVELOPER_DIR="${sp.ourXcode}"
            export PATH="${sp.ourXcode}/Contents/Developer/usr/bin/:$PATH"
          '';
        };

        ios = pkgs.mkShellNoCC {
          nativeBuildInputs = sp.buildTools;

          shellHook = ''
            export FLUTTER_ROOT="${sp.ourFlutter}"
            export LANG="en_US.UTF-8"
            export FLUTTER_NO_ANALYTICS="1"
            export CI="true"
            export DEVELOPER_DIR="${sp.ourXcode}/Contents/Developer"
            export PATH="${sp.ourXcode}/Contents/Developer/usr/bin/:$PATH"
          '';
        };
      };
    };
}
