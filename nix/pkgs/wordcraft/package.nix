{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  craft-fonts,
  craft-i18n,
  fetchgit,
  runCommand,
  pkg-config,
  makeWrapper,
  fontconfig,
  libxkbcommon,
  wayland,
  vulkan-loader,
  libGL,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "wordcraft";
  version = "0.21.0";

  src = fetchFromGitHub {
    owner = "storytold";
    repo = "wordcraft";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Qos4vrmK4DX8ZWrdjS/Y64/DbUxWjj3WgOE62qlUkg8=";
  };

  # harfbuzz-subset-sys/build.rs compiles ../../src/harfbuzz-subset.cc, which
  # lives outside the crate in the harfbuzz repository. nixpkgs vendors only
  # the crate directory, so place that amalgamation at <vendor>/src afterwards.
  cargoDeps =
    let
      harfbuzz = fetchgit {
        url = "https://github.com/storytold/harfbuzz.git";
        rev = "f32ed1e548eaa8852bff47e49a90629a013a2faa";
        hash = "sha256-PlEbAy24wV10hgRVj5hNVA+x9f6nR6ltWKOPC2LTDZw=";
      };
      vendored = rustPlatform.fetchCargoVendor {
        inherit (finalAttrs) pname version src;
        hash = "sha256-a58tG5ymz3kNeEwjGXchuc43pWskIN+MD/ToOCoy9Rw=";
      };
    in
    runCommand "${finalAttrs.pname}-${finalAttrs.version}-vendor-with-harfbuzz" { } ''
      cp -r ${vendored} $out
      chmod -R u+w $out
      # The amalgamation #includes its sources from src/ and subdirectories (OT/, graph/, ...).
      cp -r ${harfbuzz}/src $out/src
      chmod -R u+w $out/src
    '';

  # The apps embed the faces listed in CRAFT_FONTS_DIR/fonts/manifest.txt at build time
  # (build.rs). REQUIRED makes a missing bundle a build error.
  env = {
    CRAFT_FONTS_DIR = craft-fonts;
    CRAFT_FONTS_REQUIRED = "1";
    CRAFT_I18N_DIR = craft-i18n;
    CRAFT_I18N_REQUIRED = "1";
  };

  cargoBuildFlags = [
    "-p"
    "wordcraft"
    "-p"
    "wordcraft-cli"
  ];
  cargoTestFlags = [
    "-p"
    "wordcraft"
    "-p"
    "wordcraft-cli"
  ];
  # Raspberry Pi 5 (V3D 7.1): clamp the requested wgpu limits to the adapter's.
  # Scan /run/current-system/sw/share/X11/fonts (NixOS fonts.packages) for system fonts.
  patches = [
    ./wordcraft-raspi5-limits.patch
    ./wordcraft-nixos-font-dirs.patch
  ];

  # Drop [patch.crates-io] entries that Cargo.lock only lists as patch.unused.
  postPatch = ''
    sed -i -E '/^(hayro|egui_demo_lib|egui_inspection|egui_system_font_provider) = \{ git = /d' Cargo.toml

    # No upstream opt-out yet: https://github.com/storytold/craft-libs/issues/492
    substituteInPlace apps/wordcraft/src/main.rs \
      --replace-fail 'app.set_startup_update_check(true);' 'app.set_startup_update_check(false);'
  '';

  nativeBuildInputs = [
    pkg-config
  ] ++ lib.optionals stdenv.hostPlatform.isLinux [
    makeWrapper
  ];

  # Linux-only: winit/wgpu's Wayland, X11 and Vulkan/GL loader paths (macOS uses Metal).
  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    fontconfig
    libxkbcommon
    wayland
    vulkan-loader
    libGL
  ];

  # Desktop entry (Office category for the COSMIC app menu) and app icons.
  postInstall = lib.optionalString stdenv.hostPlatform.isLinux ''
    install -Dm644 packaging/linux/ai.storyteller.wordcraft.desktop \
      -t $out/share/applications
    install -Dm644 packaging/linux/ai.storyteller.wordcraft.mime.xml \
      $out/share/mime/packages/ai.storyteller.wordcraft.xml
    mkdir -p $out/share/icons
    cp -r assets/app-icon/hicolor $out/share/icons/
  '';

  # Let winit/wgpu find the GPU and display libraries at runtime.
  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    wrapProgram $out/bin/wordcraft \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          libxkbcommon
          wayland
          vulkan-loader
          libGL
        ]
      }
  '';

  doCheck = false;

  meta = {
    description = "WordCraft document editor";
    homepage = "https://github.com/storytold/wordcraft";
    changelog = "https://github.com/storytold/wordcraft/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.OR [
      lib.licenses.mit
      lib.licenses.asl20
    ];
    mainProgram = "wordcraft";
    platforms = lib.platforms.unix;
  };
})
