{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  craft-fonts,
  pkg-config,
  makeWrapper,
  fontconfig,
  libxkbcommon,
  wayland,
  vulkan-loader,
  libGL,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "gridcraft";
  version = "0.20.0";

  src = fetchFromGitHub {
    owner = "storytold";
    repo = "gridcraft";
    tag = "v${finalAttrs.version}";
    hash = "sha256-rNTqRih+U5uqQX71btA+6i3mD0lDBv5WS8zBfq7VYXw=";
  };

  cargoHash = "sha256-MY7wXgsN56KZfD17jvzUGlhUirce83R1KZp/VmsyOoo=";

  # Raspberry Pi 5 (V3D 7.1): clamp the requested wgpu limits to the adapter's.
  # craft-fonts grew an optional ninth "role" field in fonts/manifest.txt (CJK UI faces);
  # 0.20.0's manifest parsers destructure exactly eight fields and reject the new lines.
  # Accept and ignore the optional field until a gridcraft release carries the new parser.
  patches = [
    ./gridcraft-raspi5-limits.patch
    ./gridcraft-manifest-role-field.patch
  ];

  # Drop [patch.crates-io] entries that Cargo.lock only lists as patch.unused.
  postPatch = ''
    sed -i -E '/^(egui_demo_lib|egui_inspection|egui_system_font_provider) = \{ git = /d' Cargo.toml
  '';

  # The apps embed the faces listed in CRAFT_FONTS_DIR/fonts/manifest.txt at build time
  # (build.rs). REQUIRED makes a missing bundle a build error.
  env = {
    CRAFT_FONTS_DIR = craft-fonts;
    CRAFT_FONTS_REQUIRED = "1";
  };

  cargoBuildFlags = [
    "-p"
    "gridcraft"
    "-p"
    "gridcraft-cli"
  ];
  cargoTestFlags = [
    "-p"
    "gridcraft"
    "-p"
    "gridcraft-cli"
  ];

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

  # Desktop entry (Office category) and app icons, as for wordcraft.
  postInstall = lib.optionalString stdenv.hostPlatform.isLinux ''
    install -Dm644 packaging/linux/ai.storyteller.gridcraft.desktop \
      -t $out/share/applications
    install -Dm644 packaging/linux/ai.storyteller.gridcraft.mime.xml \
      $out/share/mime/packages/ai.storyteller.gridcraft.xml
    mkdir -p $out/share/icons
    cp -r assets/app-icon/hicolor $out/share/icons/
  '';

  # Let winit/wgpu find the GPU and display libraries at runtime.
  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    wrapProgram $out/bin/gridcraft \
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
    description = "GridCraft spreadsheet";
    homepage = "https://github.com/storytold/gridcraft";
    changelog = "https://github.com/storytold/gridcraft/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.OR [
      lib.licenses.mit
      lib.licenses.asl20
    ];
    mainProgram = "gridcraft";
    platforms = lib.platforms.unix;
  };
})
