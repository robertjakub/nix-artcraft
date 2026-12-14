{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  craft-fonts,
  craft-i18n,
  pkg-config,
  makeWrapper,
  fontconfig,
  libxkbcommon,
  wayland,
  vulkan-loader,
  libGL,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "figcraft";
  version = "0.20.0";

  src = fetchFromGitHub {
    owner = "storytold";
    repo = "figcraft";
    tag = "v${finalAttrs.version}";
    hash = "sha256-vcvNrNpdFQax5gHxdKYmHoQA6qP/t3+eSxmdXcJI41A=";
  };

  # Raspberry Pi 5 (V3D 7.1): clamp the requested wgpu limits to the adapter's on every start.
  patches = [
    ./figcraft-raspi5-limits.patch
  ];

  # One hash for the whole vendored tree, git dependencies included.
  cargoHash = "sha256-rFFe6BVyX3Hks53i1uLtU9gfnrGGB+b0Bd8//Hu5kfc=";

  # Drop [patch.crates-io] entries that Cargo.lock only lists as patch.unused.
  postPatch = ''
    sed -i -E '/^(egui_demo_lib|egui_inspection|egui_kittest|egui_system_font_provider) = \{ git = /d' Cargo.toml
  '';

  # The apps embed the faces listed in CRAFT_FONTS_DIR/fonts/manifest.txt at build time.
  # The UI embeds the craft-fonts faces (build.rs) and the craft-i18n locales.
  env = {
    CRAFT_FONTS_DIR = craft-fonts;
    CRAFT_FONTS_REQUIRED = "1";
    CRAFT_I18N_DIR = craft-i18n;
  };

  cargoBuildFlags = [
    "-p"
    "figcraft"
    "-p"
    "figcraft-cli"
  ];
  cargoTestFlags = [
    "-p"
    "figcraft"
    "-p"
    "figcraft-cli"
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

  # Desktop entry, MIME type and app icons.
  postInstall = lib.optionalString stdenv.hostPlatform.isLinux ''
    install -Dm644 packaging/linux/ai.storyteller.figcraft.desktop \
      -t $out/share/applications
    install -Dm644 packaging/linux/ai.storyteller.figcraft.mime.xml \
      $out/share/mime/packages/ai.storyteller.figcraft.xml
    mkdir -p $out/share/icons
    cp -r assets/app-icon/hicolor $out/share/icons/
  '';

  # Let winit/wgpu find the GPU and display libraries at runtime.
  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    wrapProgram $out/bin/figcraft \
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
    description = "FigCraft interface design and prototyping";
    homepage = "https://github.com/storytold/figcraft";
    changelog = "https://github.com/storytold/figcraft/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.OR [
      lib.licenses.mit
      lib.licenses.asl20
    ];
    mainProgram = "figcraft";
    platforms = lib.platforms.unix;
  };
})
