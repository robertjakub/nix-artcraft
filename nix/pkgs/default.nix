{ pkgs }:

let
  craft-fonts = pkgs.callPackage ./craft-fonts/package.nix { };
  craft-i18n = pkgs.callPackage ./craft-i18n/package.nix { };
in
{
  inherit craft-fonts craft-i18n;

  deckcraft = pkgs.callPackage ./deckcraft/package.nix { inherit craft-fonts; };
  gridcraft = pkgs.callPackage ./gridcraft/package.nix { inherit craft-fonts; };
  pdfcraft = pkgs.callPackage ./pdfcraft/package.nix { inherit craft-fonts craft-i18n; };
  wordcraft = pkgs.callPackage ./wordcraft/package.nix { inherit craft-fonts craft-i18n; };
}
