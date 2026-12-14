{ pkgs }:

let
  craft-fonts = pkgs.callPackage ./craft-fonts/package.nix { };
  craft-i18n = pkgs.callPackage ./craft-i18n/package.nix { };
  # Pinned to the wasm-bindgen version the upstream web builds' Cargo.lock files use.
  wasm-bindgen-cli-0-2-129 = pkgs.callPackage ./wasm-bindgen-cli/package.nix { };
in
{
  inherit craft-fonts craft-i18n;

  deckcraft = pkgs.callPackage ./deckcraft/package.nix { inherit craft-fonts; };
  figcraft = pkgs.callPackage ./figcraft/package.nix { inherit craft-fonts craft-i18n; };
  figcraft-web = pkgs.callPackage ./figcraft-web/package.nix {
    inherit craft-fonts craft-i18n;
    wasm-bindgen-cli = wasm-bindgen-cli-0-2-129;
  };
  gridcraft = pkgs.callPackage ./gridcraft/package.nix { inherit craft-fonts; };
  pdfcraft = pkgs.callPackage ./pdfcraft/package.nix { inherit craft-fonts craft-i18n; };
  pdfcraft-web = pkgs.callPackage ./pdfcraft-web/package.nix {
    inherit craft-fonts craft-i18n;
    wasm-bindgen-cli = wasm-bindgen-cli-0-2-129;
  };
  wordcraft = pkgs.callPackage ./wordcraft/package.nix { inherit craft-fonts craft-i18n; };
  wordcraft-web = pkgs.callPackage ./wordcraft-web/package.nix {
    inherit craft-fonts craft-i18n;
    wasm-bindgen-cli = wasm-bindgen-cli-0-2-129;
  };
  gridcraft-web = pkgs.callPackage ./gridcraft-web/package.nix {
    inherit craft-fonts;
    wasm-bindgen-cli = wasm-bindgen-cli-0-2-129;
  };
  deckcraft-web = pkgs.callPackage ./deckcraft-web/package.nix {
    inherit craft-fonts;
    wasm-bindgen-cli = wasm-bindgen-cli-0-2-129;
  };
}
