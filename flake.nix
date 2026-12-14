{
  description = "nix-artcraft";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];

      forAllSystems = f:
        nixpkgs.lib.genAttrs systems (system:
          f {
            pkgs = nixpkgs.legacyPackages.${system};
            inherit system;
          });
    in
    {
      packages = forAllSystems ({ pkgs, ... }:
        import ./nix/pkgs { inherit pkgs; });

      nixosModules = import ./nix/modules;

      apps = forAllSystems ({ pkgs, ... }:
        import ./nix/apps { inherit pkgs; });

      overlays.default = final: _prev: {
        artcraft = import ./nix/pkgs { pkgs = final; };
      };

      devShells = forAllSystems ({ pkgs, ... }: {
        default = pkgs.mkShell {
          packages = with pkgs; [
            git
            nixpkgs-fmt
          ];
        };
      });

      formatter = forAllSystems ({ pkgs, ... }: pkgs.writeShellScriptBin "formatter" ''exec ${pkgs.nixpkgs-fmt}/bin/nixpkgs-fmt "''${@:-.}"'');

      checks = forAllSystems ({ pkgs, system }: {
        build = self.packages.${system}.default;
      });
    };
}
