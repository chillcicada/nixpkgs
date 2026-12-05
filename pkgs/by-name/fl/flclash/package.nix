{
  lib,
  fetchFromGitHub,
  flutter350,
  buildGoModule,
  rustPlatform,
  yq-go,
  dbip-asn-lite, # asn.mmdb
  v2ray-domain-list-community, # geosite.dat
  keybinder3,
  libayatana-appindicator,
  gtk3,
  sqlite,
  pkg-config,
  makeDesktopItem,
  copyDesktopItems,
  imagemagick,
  runCommand,
  _experimental-update-script-combinators,
  nix-update-script,
}:

flutter350.buildFlutterApplication (finalAttrs: {
  pname = "flclash";
  version = "0.9.5";

  src = fetchFromGitHub {
    owner = "concord-net";
    repo = "FlClash";
    tag = "v${finalAttrs.version}";
    hash = "sha256-+EBrNQnR4o6LShhN/g3fUQT8Ef6FFJjnuFLwFMGexH0=";
    preFetch = ''
      export GIT_CONFIG_COUNT=1
      export GIT_CONFIG_KEY_0=url.https://github.com/.insteadOf
      export GIT_CONFIG_VALUE_0=git@github.com:
    '';
    fetchSubmodules = true;
  };

  pubspecLock = lib.importJSON ./pubspec.lock.json;

  patches = [
    ./remove-final-parameter-modifier.patch
    ./skip-helper-service.patch
  ];

  nativeBuildInputs = [
    copyDesktopItems
    yq-go
    imagemagick
  ];

  buildInputs = [
    keybinder3
    libayatana-appindicator
  ];

  preBuild = ''
    export flutterBuildFlags="$flutterBuildFlags --dart-define=APP_ENV=stable"

    yq -i '.hooks.user_defines.setup.build_assets = false' pubspec.yaml
    yq -i '.hooks.user_defines.rust_api.build_assets = false' pubspec.yaml

    mkdir -p libclash/linux
    cp ${lib.getExe finalAttrs.passthru.core} libclash/linux/FlClashCore
  '';

  postInstall = ''
    mkdir -p $out/share/icons/hicolor/512x512/apps
    magick assets/images/icon.png -resize 512x512 $out/share/icons/hicolor/512x512/apps/flclash.png

    mkdir -p $out/app/flclash/data/flutter_assets/assets/data
    pushd $out/app/flclash/data/flutter_assets/assets/data
    ln -sf ${dbip-asn-lite.mmdb} ASN.mmdb
    ln -sf ${v2ray-domain-list-community}/share/v2ray/geosite.dat GEOSITE.dat
    popd

    install -Dm755 ${finalAttrs.passthru.rust_api}/lib/librust_api.so $out/app/flclash/lib/librust_api.so
  '';

  extraWrapProgramArgs = [
    "--prefix"
    "LD_LIBRARY_PATH"
    ":"
    "${placeholder "out"}/app/flclash/lib:${lib.makeLibraryPath [ sqlite ]}"
    "--run"
    ''
      if [ -n "''${WAYLAND_DISPLAY:-}" ] && [ -n "''${DISPLAY:-}" ]; then
        export GDK_BACKEND=x11
      fi
    ''
  ];

  desktopItems = [
    (makeDesktopItem {
      name = "flclash";
      exec = "FlClash %U";
      icon = "flclash";
      genericName = "FlClash";
      desktopName = "FlClash";
      categories = [ "Network" ];
      startupWMClass = "com.follow.clash";
      keywords = [
        "FlClash"
        "Clash"
        "ClashMeta"
        "Proxy"
      ];
    })
  ];

  passthru = {
    core = buildGoModule {
      pname = "flclash-core";
      inherit (finalAttrs) version src;

      _structuredAttrs = true;
      vendorHash = "sha256-UqV876KJcvr4xCdo2SktvGdNaj0v9YgADPWV6Pu22aQ=";
      modRoot = "core";
      env.CGO_ENABLED = 0;
      ldflags = [
        "-s"
        "-w"
      ];
      tags = [ "with_gvisor" ];
      subPackages = [ "cmd/core" ];
      meta = finalAttrs.meta // {
        description = "Core for FlClash";
        mainProgram = "core";
      };
    };
    rust_api = rustPlatform.buildRustPackage {
      pname = "flclash-rust_api";
      inherit (finalAttrs) version src;

      _structuredAttrs = true;
      cargoRoot = "plugins/rust_api/rust";
      buildAndTestSubdir = "plugins/rust_api/rust";
      cargoHash = "sha256-PbZtKbvjgfQSbIuPO43SBsD7BeLWa2dlB4DdDaz6G7I=";

      nativeBuildInputs = [ pkg-config ];
      buildInputs = [ gtk3 ];

      passthru.libraryPath = "lib/librust_api.so";
    };
    pubspecSource =
      runCommand "pubspec.lock.json"
        {
          inherit (finalAttrs) src patches;
          _structuredAttrs = true;
          nativeBuildInputs = [ yq-go ];
        }
        ''
          yq eval --output-format=json --prettyPrint $src/pubspec.lock > "$out"
        '';
    updateScript = _experimental-update-script-combinators.sequence [
      (nix-update-script {
        extraArgs = [
          "--subpackage"
          "core"
          "--subpackage"
          "rust_api"
          "--use-github-releases"
        ];
      })
      (
        (_experimental-update-script-combinators.copyAttrOutputToFile "flclash.pubspecSource" ./pubspec.lock.json)
        // {
          supportedFeatures = [ ];
        }
      )
    ];
  };

  meta = {
    description = "Multi-platform proxy client based on ClashMeta, simple and easy to use, open-source and ad-free";
    homepage = "https://github.com/concord-net/FlClash";
    changelog = "https://github.com/concord-net/FlClash/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.gpl3Plus;
    maintainers = with lib.maintainers; [ chillcicada ];
    mainProgram = "FlClash";
    platforms = lib.platforms.linux;
  };
})
