{
  lib,
  rustPlatform,
  fetchCrate,
  buildWasmBindgenCli,
}:

let
  # Must equal the `wasm-bindgen` version in every upstream Cargo.lock that builds for the web
  # (gridcraft, deckcraft, pdfcraft, wordcraft all pin 0.2.129). The CLI and the library must match.
  version = "0.2.129";

  src = fetchCrate {
    pname = "wasm-bindgen-cli";
    inherit version;
    hash = "sha256-pcecKQd7E8Opw6bkFoE569epUi7gh5qpQF1e5PJY6V8=";
  };

  cargoDeps = rustPlatform.fetchCargoVendor {
    pname = "wasm-bindgen-cli";
    inherit version src;
    hash = "sha256-vmUrWVU7kPJJxO5qIVeAkwQyWDELO1Z4Z5gitz2kco8=";
  };
in

buildWasmBindgenCli {
  inherit version src cargoDeps;
}
