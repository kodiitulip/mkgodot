# Godot Flake

A flake for packaging Godot applications with Nix Package Manager.

## Features

- Build targets using `nix build`
- Supported targets: Linux/X11 and Windows
- Additional target to automatically patch the Linux target for NixOS

### Continuous Integration

Use `nix build .#TARGET` to build the specified target, compatible with any CI workflow.

#### Example CI workflow

```yaml
name: Nix build CI

on:
  push:
    branches: ["main"]
  pull_request:
    branches: ["main"]
  workflow_dispatch:

jobs:
  build:
    runs-on: ubuntu-latest

    steps:
      - uses: actions/checkout@v3
      - uses: cachix/install-nix-action@v31
        with:
          nix_path: nixpkgs=channel:nixos-unstable
          github_access_token: ${{ secrets.GITHUB_TOKEN }}

      # completely optional. usefull when you need to use the devShell of your
      # flake on the ci.
      - name: Pre-build devShell
        shell: bash
        run: nix build --no-link .#devShells.$(nix eval --impure --raw --expr 'builtins.currentSystem').default

      - name: Build linux binary
        # this will use the nix development enviroment. (optional)
        shell: "nix develop -c bash -e {0}"
        run: nix build .#linux

      - name: Build and run nixos wrapper
        run: nix run .#nixos -- --headless --quit

      - name: Build windows binary
        run: nix build .#windows
```

## Usage

On your flake

```nix
{
    # Include this flake on your inputs
    inputs = {
        nixpkgs.url = "nixpkgs/nixos-unstable";
        mkgodot.url = "github:kodiitulip/mkgodot";
    };

    outputs =
        {
            self,
            nixpkgs,
            mkgodot,
            ...
        }:
        let
            inherit (nixpkgs) lib legacyPackages;
            # helper to create for all systems
            forAllSystems =
                func: lib.genAttrs lib.systems.flakeExposed (system:
                    func legacyPackages.${system} system);
        in
        {
            packages = forAllSystems (
                pkgs: system:
                let
                    # get the mkGodot derivation
                    mkGodot = pkgs.callPackage mkgodot.lib.mkGodot {
                        # you can tecnically change the godot version here
                        # by default it uses the nixpkgs#godot
                        #
                        # godot = pkgs.godot_4_5
                    };
                    # get the mkNixosPatch derivation
                    mkNixosPatch = pkgs.callPackage mkgodot.lib.mkNixosPatch { };
                in
                {
                    # use the mkGodot derivation to package the godot application.
                    # will output to result as usual
                    linux = mkGodot {
                        pname = "ApplicationName";
                        version = "1.0.0";
                        src = ./.;
                        preset = "linux";
                        meta = { }; # optional meta
                    };
                };
            )
        };
}

```

## Credits

A lot of the code was taken from this repository:
[Martin-Lndbl/godot-flake](https://github.com/Martin-Lndbl/godot-flake)
