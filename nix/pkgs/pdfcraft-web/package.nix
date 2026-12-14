{
  lib,
  rustPlatform,
  fetchFromGitHub,
  wasm-bindgen-cli,
  trunk,
  binaryen,
  lld,
  craft-fonts,
  craft-i18n,
}:

let
  # craft-libs at the rev pdfcraft pins. Its root workspace excludes vendor/krilla, vendor/hayro*,
  # vendor/linesweeper and vendor/vello_*, so cargo cannot resolve them through the git patches;
  # they are pointed at their directories in this checkout instead (same as the native package).
  craftLibs = fetchFromGitHub {
    owner = "storytold";
    repo = "craft-libs";
    rev = "9888a585552d872ec94734daf064f96a0a25c41e";
    hash = "sha256-ILsUSL0b4cTyd9SONLX33ciUnU3AC6e2skiYTxBcPXg=";
  };
in

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "pdfcraft-web";
  version = "0.23.2";

  src = fetchFromGitHub {
    owner = "storytold";
    repo = "pdfcraft";
    tag = "v${finalAttrs.version}";
    hash = "sha256-vtTyfe4I65pcPxSBg9jaXex8LF9s23sFitPBT3/GXOw=";
  };

  cargoHash = "sha256-XmJ1BXzxoIokmqZmYdVOMMfn2XkcVBwjH9N8ZlraGOs=";

  # Drop [patch.crates-io] entries that Cargo.lock only lists as patch.unused, and point the
  # craft-libs crates that live outside the root workspace at the checkout above.
  postPatch = ''
    sed -i -E '/^(egui_demo_lib|egui_inspection|egui_system_font_provider) = \{ git = /d' Cargo.toml

    for c in krilla hayro hayro-interpret hayro-syntax hayro-jbig2 hayro-cmap hayro-postscript linesweeper; do
      sed -i -E "s|^$c = \{ git = \"https://github.com/storytold/craft-libs\".*|$c = { path = \"${craftLibs}/vendor/$c\" }|" Cargo.toml
    done
  '';

  env = {
    CRAFT_FONTS_DIR = craft-fonts;
    CRAFT_FONTS_REQUIRED = "1";
    CRAFT_I18N_DIR = craft-i18n;
    CRAFT_I18N_REQUIRED = "1";
    # Same memory limits as the native build: the release LTO link does not fit the 11 GB builder.
    CARGO_PROFILE_RELEASE_LTO = "off";
    CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "16";
    CARGO_BUILD_JOBS = "2";
  };

  nativeBuildInputs = [
    trunk
    binaryen
    wasm-bindgen-cli
    lld
  ];

  # trunk drives cargo for wasm32-unknown-unknown and runs wasm-bindgen and wasm-opt itself.
  # apps/pdfcraft-web/Trunk.toml sets dist = "../../dist/web" and public_url = "./", and its
  # post_build hook runs `cargo xtask web-worker-link`.
  buildPhase = ''
    runHook preBuild

    lockVersion=$(grep -A1 '^name = "wasm-bindgen"$' Cargo.lock | tail -n1 | cut -d'"' -f2)
    if [ "$lockVersion" != "${wasm-bindgen-cli.version}" ]; then
      echo "error: Cargo.lock pins wasm-bindgen $lockVersion but wasm-bindgen-cli is ${wasm-bindgen-cli.version}" >&2
      exit 1
    fi

    export HOME=$TMPDIR
    (cd apps/pdfcraft-web && trunk build --release)

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -R dist/web/. $out/
    runHook postInstall
  '';

  doCheck = false;

  meta = {
    description = "PdfCraft PDF editor, browser build";
    homepage = "https://github.com/storytold/pdfcraft";
    changelog = "https://github.com/storytold/pdfcraft/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
})
