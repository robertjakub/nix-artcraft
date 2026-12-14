{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:

# Shared font bundle for the Crafting Apps. The apps read CRAFT_FONTS_DIR at build time:
# their build.rs embeds the faces listed in fonts/manifest.txt (and the latin and
# simplified-chinese manifests) into the binary. Pinned to a commit, since the repo has no tags.
stdenvNoCC.mkDerivation {
  pname = "craft-fonts";
  version = "0-unstable-2026-12-13";

  src = fetchFromGitHub {
    owner = "storytold";
    repo = "craft-fonts";
    rev = "24784f1552471dad877558495d2f3acfc50430c5";
    hash = "sha256-TbPKMTDVKYPhPsm8tmvWiNGtFAUpJ2nzSbuU5sW3zss=";
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r fonts $out/fonts
    runHook postInstall
  '';

  meta = {
    description = "Shared font bundle for the Crafting Apps (CRAFT_FONTS_DIR)";
    homepage = "https://github.com/storytold/craft-fonts";
    license = lib.licenses.OR [
      lib.licenses.mit
      lib.licenses.asl20
    ];
    platforms = lib.platforms.all;
  };
}
