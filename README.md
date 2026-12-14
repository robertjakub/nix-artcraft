# nix-artcraft

Nix flake that packages the Craft applications (`deckcraft`, `gridcraft`,
`pdfcraft`, `wordcraft`, and their browser `-web` builds) plus shared
dependencies (`craft-fonts`, `craft-i18n`).

Supported systems: `x86_64-linux`, `aarch64-linux`, `aarch64-darwin`.

## Packages

| Attribute | Description |
| --- | --- |
| `deckcraft` | Deck application (native, Wayland by default) |
| `gridcraft` | Grid application (native) |
| `pdfcraft` | PDF application (native) |
| `wordcraft` | Word-processing application (native) |
| `gridcraft-web` | Browser (wasm) build of gridcraft |
| `deckcraft-web` | Browser (wasm) build of deckcraft |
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

### Use from another flake

Add the input:

```nix
{
  inputs.artcraft.url = "github:<owner>/nix-artcraft";

  outputs = { self, nixpkgs, artcraft }: {
    # Direct package reference
    packages.x86_64-linux.deckcraft = artcraft.packages.x86_64-linux.deckcraft;
  };
}
```

Or use the overlay to expose the packages in your own `pkgs`:

```nix
nixpkgs.overlays = [ artcraft.overlays.default ];
environment.systemPackages = [ pkgs.deckcraft pkgs.pdfcraft ];
```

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
