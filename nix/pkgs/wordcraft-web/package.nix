{
  lib,
  rustPlatform,
  fetchFromGitHub,
  fetchgit,
  runCommand,
  wasm-bindgen-cli,
  trunk,
  binaryen,
  lld,
  craft-fonts,
  craft-i18n,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "wordcraft-web";
  version = "0.21.0";

  src = fetchFromGitHub {
    owner = "storytold";
    repo = "wordcraft";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Qos4vrmK4DX8ZWrdjS/Y64/DbUxWjj3WgOE62qlUkg8=";
  };

  # Same vendoring as the native wordcraft package: harfbuzz-subset-sys compiles a
  # harfbuzz amalgamation that lives outside the crate, so place its src/ next to the vendor dir.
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
      cp -r ${harfbuzz}/src $out/src
      chmod -R u+w $out/src
    '';

  # Same workspace fix as the native package: drop [patch.crates-io] entries that
  # Cargo.lock only lists as patch.unused.
  postPatch = ''
    sed -i -E '/^(hayro|egui_demo_lib|egui_inspection|egui_system_font_provider) = \{ git = /d' Cargo.toml
  '';

  env = {
    CRAFT_FONTS_DIR = craft-fonts;
    CRAFT_FONTS_REQUIRED = "1";
    CRAFT_I18N_DIR = craft-i18n;
    CRAFT_I18N_REQUIRED = "1";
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
    (cd apps/wordcraft-web && trunk build --release)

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
    description = "WordCraft document editor, browser build";
    homepage = "https://github.com/storytold/wordcraft";
    changelog = "https://github.com/storytold/wordcraft/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.OR [
      lib.licenses.mit
      lib.licenses.asl20
    ];
    platforms = lib.platforms.all;
  };
})
