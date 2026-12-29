{
  lib,
  rustPlatform,
  fetchFromGitHub,
  craft-fonts,
  wasm-bindgen-cli,
  trunk,
  binaryen,
  lld,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "gridcraft-web";
  version = "0.20.0";

  src = fetchFromGitHub {
    owner = "storytold";
    repo = "gridcraft";
    tag = "v${finalAttrs.version}";
    hash = "sha256-rNTqRih+U5uqQX71btA+6i3mD0lDBv5WS8zBfq7VYXw=";
  };

  # Same lockfile as the native package, so the vendored dependencies are identical.
  cargoHash = "sha256-MY7wXgsN56KZfD17jvzUGlhUirce83R1KZp/VmsyOoo=";

  # The ui-egui build script parses the same craft-fonts manifest; accept its optional
  # ninth field (see the comment in ../gridcraft/package.nix).
  patches = [
    ../gridcraft/gridcraft-manifest-role-field.patch
  ];

  # Drop [patch.crates-io] entries that Cargo.lock only lists as patch.unused.
  postPatch = ''
    sed -i -E '/^(egui_demo_lib|egui_inspection|egui_system_font_provider) = \{ git = /d' Cargo.toml
  '';

  # The app embeds the faces listed in CRAFT_FONTS_DIR/fonts/manifest.txt at build time.
  env = {
    CRAFT_FONTS_DIR = craft-fonts;
    CRAFT_FONTS_REQUIRED = "1";
  };

  nativeBuildInputs = [
    trunk
    binaryen
    wasm-bindgen-cli
    lld
  ];

  # trunk drives cargo for wasm32-unknown-unknown and runs wasm-bindgen and wasm-opt itself.
  # Trunk.toml sets dist = "../../dist/web" and public_url = "./" (relative paths).
  buildPhase = ''
    runHook preBuild

    lockVersion=$(grep -A1 '^name = "wasm-bindgen"$' Cargo.lock | tail -n1 | cut -d'"' -f2)
    if [ "$lockVersion" != "${wasm-bindgen-cli.version}" ]; then
      echo "error: Cargo.lock pins wasm-bindgen $lockVersion but wasm-bindgen-cli is ${wasm-bindgen-cli.version}" >&2
      exit 1
    fi

    export HOME=$TMPDIR
    (cd apps/gridcraft-web && trunk build --release)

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
    description = "GridCraft spreadsheet, browser build";
    homepage = "https://github.com/storytold/gridcraft";
    changelog = "https://github.com/storytold/gridcraft/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.OR [
      lib.licenses.mit
      lib.licenses.asl20
    ];
    platforms = lib.platforms.all;
  };
})
