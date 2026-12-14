{ pkgs }:

{
  # Updates the version, revision and hash pins of every package in nix/pkgs.
  update = {
    type = "app";
    program = pkgs.lib.getExe (pkgs.writeShellApplication {
      name = "artcraft-update";
      runtimeInputs = with pkgs; [
        coreutils
        curl
        gawk
        git
        gnugrep
        gnused
        jq
        nix
      ];
      text = builtins.readFile ./update.sh;
    });
  };
}
