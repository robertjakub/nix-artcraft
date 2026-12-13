{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  craft-fonts,
  craft-i18n,
  cmake,
  pkg-config,
  makeWrapper,
  fontconfig,
  libxkbcommon,
  wayland,
  vulkan-loader,
  libGL,
}:

let
  # craft-libs at the rev pdfcraft pins. Its root workspace excludes vendor/krilla, vendor/hayro*,
  # vendor/linesweeper and vendor/vello_*, so cargo cannot resolve them through the git patches;
  # they are pointed at their directories in this checkout instead.
  craftLibs = fetchFromGitHub {
    owner = "storytold";
    repo = "craft-libs";
    rev = "9888a585552d872ec94734daf064f96a0a25c41e";
    hash = "sha256-ILsUSL0b4cTyd9SONLX33ciUnU3AC6e2skiYTxBcPXg=";
  };
in

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "pdfcraft";
  version = "0.23.2";

  src = fetchFromGitHub {
    owner = "storytold";
    repo = "pdfcraft";
    tag = "v${finalAttrs.version}";
    hash = "sha256-vtTyfe4I65pcPxSBg9jaXex8LF9s23sFitPBT3/GXOw=";
  };

  cargoHash = "sha256-XmJ1BXzxoIokmqZmYdVOMMfn2XkcVBwjH9N8ZlraGOs=";

  # Drop [patch.crates-io] entries that Cargo.lock only lists as patch.unused.
  postPatch = ''
    sed -i -E '/^(egui_demo_lib|egui_inspection|egui_system_font_provider) = \{ git = /d' Cargo.toml

    for c in krilla hayro hayro-interpret hayro-syntax hayro-jbig2 hayro-cmap hayro-postscript linesweeper; do
      sed -i -E "s|^$c = \{ git = \"https://github.com/storytold/craft-libs\".*|$c = { path = \"${craftLibs}/vendor/$c\" }|" Cargo.toml
    done
  '';

  # The UI embeds the craft-fonts faces (build.rs) and the craft-i18n locales.
  # REQUIRED makes a missing bundle a build error.
  env = {
    CRAFT_FONTS_DIR = craft-fonts;
    CRAFT_FONTS_REQUIRED = "1";
    CRAFT_I18N_DIR = craft-i18n;
    CRAFT_I18N_REQUIRED = "1";
  };

  # The release profile (lto = "thin", codegen-units = 1) runs out of memory linking on the 11 GB
  # aarch64 builder; trade some runtime optimisation for a link that fits.
  env.CARGO_PROFILE_RELEASE_LTO = "off";
  env.CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "16";
  # Fewer parallel rustc processes keep peak memory under the 11 GB of the aarch64 builder.
  env.CARGO_BUILD_JOBS = "2";

  # The builder exports AWS_LC_SYS_USE_SYSTEM=1 but no system AWS-LC is installed. aws-lc-sys
  # treats the variable as set, so unset it to build AWS-LC from source.
  preBuild = ''
    unset AWS_LC_SYS_USE_SYSTEM
  '';

  cargoBuildFlags = [
    "-p"
    "pdfcraft"
    "-p"
    "pdfcraft-cli"
  ];
  cargoTestFlags = [
    "-p"
    "pdfcraft"
    "-p"
    "pdfcraft-cli"
  ];

  nativeBuildInputs = [
    cmake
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

  # Desktop entry (Office category), MIME type and app icons, as for the other apps.
  postInstall = lib.optionalString stdenv.hostPlatform.isLinux ''
    install -Dm644 packaging/linux/ai.storyteller.pdfcraft.desktop \
      -t $out/share/applications
    install -Dm644 packaging/linux/ai.storyteller.pdfcraft.mime.xml \
      $out/share/mime/packages/ai.storyteller.pdfcraft.xml
    mkdir -p $out/share/icons
    cp -r assets/app-icon/hicolor $out/share/icons/
  '';

  # Let winit/wgpu find the GPU and display libraries at runtime.
  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    wrapProgram $out/bin/pdfcraft \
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
    description = "PdfCraft PDF editor";
    homepage = "https://github.com/storytold/pdfcraft";
    changelog = "https://github.com/storytold/pdfcraft/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.mit;
    mainProgram = "pdfcraft";
    platforms = lib.platforms.unix;
  };
})
