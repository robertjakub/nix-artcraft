{
  lib,
  rustPlatform,
  fetchFromGitHub,
  craft-fonts,
  craft-i18n,
  wasm-bindgen-cli,
  trunk,
  binaryen,
  lld,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "figcraft-web";
  version = "0.20.0";

  src = fetchFromGitHub {
    owner = "storytold";
    repo = "figcraft";
    tag = "v${finalAttrs.version}";
    hash = "sha256-vcvNrNpdFQax5gHxdKYmHoQA6qP/t3+eSxmdXcJI41A=";
  };

  # Same lockfile as the native package, so the vendored dependencies are identical.
  cargoHash = "sha256-rFFe6BVyX3Hks53i1uLtU9gfnrGGB+b0Bd8//Hu5kfc=";

  # Drop [patch.crates-io] entries that Cargo.lock only lists as patch.unused.
  postPatch = ''
    sed -i -E '/^(egui_demo_lib|egui_inspection|egui_kittest|egui_system_font_provider) = \{ git = /d' Cargo.toml
  '';

  # The app embeds the faces listed in CRAFT_FONTS_DIR/fonts/manifest.txt at build time,
  # and the craft-i18n locales.
  env = {
    CRAFT_FONTS_DIR = craft-fonts;
    CRAFT_FONTS_REQUIRED = "1";
    CRAFT_I18N_DIR = craft-i18n;
  };

  nativeBuildInputs = [
    trunk
    binaryen
    wasm-bindgen-cli
    lld
  ];

  # trunk drives cargo for wasm32-unknown-unknown and runs wasm-bindgen and wasm-opt itself.
  buildPhase = ''
    runHook preBuild

    lockVersion=$(grep -A1 '^name = "wasm-bindgen"$' Cargo.lock | tail -n1 | cut -d'"' -f2)
    if [ "$lockVersion" != "${wasm-bindgen-cli.version}" ]; then
      echo "error: Cargo.lock pins wasm-bindgen $lockVersion but wasm-bindgen-cli is ${wasm-bindgen-cli.version}" >&2
      exit 1
    fi

    export HOME=$TMPDIR
    (cd apps/figcraft-web && trunk build --release)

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
    description = "FigCraft interface design and prototyping, browser build";
    homepage = "https://github.com/storytold/figcraft";
    changelog = "https://github.com/storytold/figcraft/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
})
