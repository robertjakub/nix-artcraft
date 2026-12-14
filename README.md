# nix-artcraft

Nix flake that packages the selected Craft applications (and their browser
`-web` builds) plus shared dependencies (`craft-fonts`, `craft-i18n`).

Supported systems: `x86_64-linux`, `aarch64-linux`, `aarch64-darwin`.

The packages include fixes for Raspberry Pi 5 (`aarch64-linux`). On Wayland
compositors the native apps should run under Wayland, which is the preferred
display backend.

## Packages

| Attribute | Description |
| --- | --- |
| `deckcraft` | Deck application (native, Wayland by default) |
| `gridcraft` | Grid application (native) |
| `figcraft` | FigCraft interface design and prototyping (native) |
| `pdfcraft` | PDF application (native) |
| `wordcraft` | Word-processing application (native) |
| `deckcraft-web` | Browser (wasm) build of deckcraft |
| `figcraft-web` | Browser (wasm) build of figcraft |
| `gridcraft-web` | Browser (wasm) build of gridcraft |
| `pdfcraft-web` | Browser (wasm) build of pdfcraft |
| `wordcraft-web` | Browser (wasm) build of wordcraft |
| `craft-fonts` | Shared font package used by the apps |
| `craft-i18n` | Shared translation data used by the apps |

## Usage

### Build a package

```sh
nix build .#deckcraft
ls ./result
```

Replace `deckcraft` with any attribute from the table above.

### Run a package

```sh
nix run .#gridcraft
```

### Build everything

```sh
nix build .#default      # or: nix flake check
```

### Development shell

Provides `git` and `nixpkgs-fmt`:

```sh
nix develop
```

### Format Nix files

```sh
nix fmt
```

### Update package versions

`nix run .#update` refreshes the pins in `nix/pkgs`:

- Tag-pinned packages move to the latest GitHub release.
- `craft-fonts`, `craft-i18n` and `craft-libs` move to the default-branch HEAD.
  `craft-i18n` also gets a `0-unstable-<date>` version.
- `cargoHash` and the wordcraft vendor hash are recomputed by a build.

```sh
nix run .#update -- --dry-run          # show what would change, change nothing
nix run .#update                       # update every package
nix run .#update -- wordcraft-web      # update only the named entries
```

Set `GITHUB_TOKEN` to avoid GitHub API rate limits. Review the result with
`git diff -- nix/pkgs`, then build the changed packages. The nixpkgs input
(`flake.lock`) and the harfbuzz fork rev used by wordcraft are not updated;
update them manually with `nix flake update` and by editing `wordcraft/package.nix`.

### Use from another flake

Add the input:

```nix
{
  inputs.artcraft.url = "github:robertjakub/nix-artcraft";

  outputs = { self, nixpkgs, artcraft }: {
    # Direct package reference
    packages.x86_64-linux.deckcraft = artcraft.packages.x86_64-linux.deckcraft;
  };
}
```

Or use the overlay to expose the packages under your own `pkgs.artcraft` namespace.
A complete NixOS `flake.nix` you can copy and adapt:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    artcraft.url = "github:robertjakub/nix-artcraft";
  };

  outputs = { self, nixpkgs, artcraft }: {
    nixosConfigurations.<hostname> = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";   # or aarch64-linux, e.g. Raspberry Pi 5
      modules = [
        ({ pkgs, ... }: {
          nixpkgs.overlays = [ artcraft.overlays.default ];
          environment.systemPackages = [
            pkgs.artcraft.deckcraft
            pkgs.artcraft.pdfcraft
          ];
        })
      ];
    };
  };
}
```

Replace `<hostname>` with your machine's hostname.

### NixOS modules

`nixosModules` is exported but currently contains no modules
(`nix/modules/default.nix` is a placeholder).

## Layout

```
flake.nix              flake entry point (packages, overlay, devShell, formatter, checks)
nix/pkgs/default.nix   package set; add new packages here
nix/pkgs/<name>/       package.nix and any patches for that package
nix/modules/           NixOS/home-manager modules (empty for now)
```

Each package directory contains a `package.nix` built with `callPackage`.
Some packages carry `*-raspi5-limits.patch` or `*-nixos-font-dirs.patch`
files applied on top of the upstream source.

## Adding a package

1. Create `nix/pkgs/<name>/package.nix`.
2. Register it in `nix/pkgs/default.nix`.
3. Run `nix build .#<name>` to verify.
