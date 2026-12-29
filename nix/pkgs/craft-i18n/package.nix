{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:

# Shared translations and proofing language data for the Crafting Apps. WordCraft's
# ui-egui build.rs reads CRAFT_I18N_DIR and embeds the locales at build time.
# Pinned to a commit, since the repo has no tags.
stdenvNoCC.mkDerivation {
  pname = "craft-i18n";
  version = "0-unstable-2026-12-29";

  src = fetchFromGitHub {
    owner = "storytold";
    repo = "craft-i18n";
    rev = "215298b31347ea2dbec43179032947458ee1ffdd";
    hash = "sha256-SAlflMvdqe4JrE5VcaZc41dRvQBYZ5qkMgyAzoM9/As=";
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -R locales language-data $out/
    runHook postInstall
  '';

  meta = {
    description = "Shared translations and proofing language data for the Crafting Apps (CRAFT_I18N_DIR)";
    homepage = "https://github.com/storytold/craft-i18n";
    license = lib.licenses.OR [
      lib.licenses.mit
      lib.licenses.asl20
    ];
    platforms = lib.platforms.all;
  };
}
