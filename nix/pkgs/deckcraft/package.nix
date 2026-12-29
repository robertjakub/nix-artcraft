{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  craft-fonts,
  pkg-config,
  makeWrapper,
  alsa-lib,
  fontconfig,
  libxkbcommon,
  wayland,
  vulkan-loader,
  libGL,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "deckcraft";
  version = "0.21.0";

  src = fetchFromGitHub {
    owner = "storytold";
    repo = "deckcraft";
    tag = "v${finalAttrs.version}";
    hash = "sha256-rx1P4ImOBq0VhUF0Iv3TJWSLjE/VZyrfCeqeIxTsOoY=";
  };

  cargoHash = "sha256-/y5Pwj9ZdlA2XCwJE8ScIpLpPZ7fdXyuXtUqu0y0DRg=";

  # Raspberry Pi 5 (V3D 7.1): clamp the requested wgpu limits to the adapter's.
  patches = [
    ./deckcraft-raspi5-limits.patch
  ];

  # Drop [patch.crates-io] entries that Cargo.lock only lists as patch.unused.
  postPatch = ''
    sed -i -E '/^(egui_demo_lib|egui_extras|egui_inspection|egui_system_font_provider) = \{ git = /d' Cargo.toml

    # No upstream opt-out yet: https://github.com/storytold/craft-libs/issues/492
    substituteInPlace apps/deckcraft/src/main.rs \
      --replace-fail 'app.enable_update_checks();' '// app.enable_update_checks();'

    # Upstream builds winit with default-features = false and only "x11", so the Wayland
    # backend is compiled out. Enable it (dlopen'd at runtime, libs come from the wrapper).
    substituteInPlace apps/deckcraft/Cargo.toml \
      --replace-fail 'winit = { version = "0.30", default-features = false, features = ["x11"] }' \
                     'winit = { version = "0.30", default-features = false, features = ["x11", "wayland", "wayland-dlopen"] }'
  '';

  # The apps embed the faces listed in CRAFT_FONTS_DIR/fonts/manifest.txt at build time
  # (build.rs). REQUIRED makes a missing bundle a build error.
  env = {
    CRAFT_FONTS_DIR = craft-fonts;
    CRAFT_FONTS_REQUIRED = "1";
  };

  cargoBuildFlags = [
    "-p"
    "deckcraft"
    "-p"
    "deckcraft-cli"
  ];
  cargoTestFlags = [
    "-p"
    "deckcraft"
    "-p"
    "deckcraft-cli"
  ];

  nativeBuildInputs = [
    pkg-config
  ] ++ lib.optionals stdenv.hostPlatform.isLinux [
    makeWrapper
  ];

  # Linux-only: winit/wgpu's Wayland, X11 and Vulkan/GL loader paths (macOS uses Metal).
  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    alsa-lib
    fontconfig
    libxkbcommon
    wayland
    vulkan-loader
    libGL
  ];

  # Desktop entry (Office category) and app icons, as for wordcraft.
  postInstall = lib.optionalString stdenv.hostPlatform.isLinux ''
    install -Dm644 packaging/linux/ai.storyteller.deckcraft.desktop \
      -t $out/share/applications
    install -Dm644 packaging/linux/ai.storyteller.deckcraft.mime.xml \
      $out/share/mime/packages/ai.storyteller.deckcraft.xml
    mkdir -p $out/share/icons
    cp -r assets/app-icon/hicolor $out/share/icons/
  '';

  # Let winit/wgpu find the GPU and display libraries at runtime.
  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    # Start on native Wayland even when DISPLAY is set (DeckCraft otherwise picks X11).
    wrapProgram $out/bin/deckcraft \
      --set DECKCRAFT_WAYLAND 1 \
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
    description = "DeckCraft presentation app";
    homepage = "https://github.com/storytold/deckcraft";
    changelog = "https://github.com/storytold/deckcraft/releases/tag/${finalAttrs.src.tag}";
    license =
      with lib.licenses;
      AND [
        (OR [
          mit
          asl20
        ])
        ofl
      ];
    mainProgram = "deckcraft";
    platforms = lib.platforms.unix;
  };
})
