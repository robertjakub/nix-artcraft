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
        "x86_64-darwin"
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
        let
          custom = import ./nix/pkgs { inherit pkgs; };
        in
        custom // { default = custom.nix-artcraft; });

      nixosModules = import ./nix/modules;

      devShells = forAllSystems ({ pkgs, ... }: {
        default = pkgs.mkShell {
          packages = with pkgs; [
            git
            nixpkgs-fmt
          ];
        };
      });

      formatter = forAllSystems ({ pkgs, ... }: pkgs.nixpkgs-fmt);

      checks = forAllSystems ({ pkgs, system }: {
        build = self.packages.${system}.default;
      });
    };
}
