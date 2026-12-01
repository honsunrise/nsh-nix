# nsh-nix

Unofficial Nix flake packaging the [Native Shell (`nsh`)](https://github.com/longbridge/nsh) CLI for `x86_64-linux`, `aarch64-linux`, and `aarch64-darwin`.

> [!NOTE]
> Upstream Nix packaging ([longbridge/nsh#3623](https://github.com/longbridge/nsh/pull/3623)) is currently deferred. This repository provides a standalone flake tracking `longbridge/nsh` in the meantime, and will be archived once official Nix flake support lands upstream.

## Usage

### Run directly

```sh
nix run github:honsunrise/nsh-nix -- --version
```

### Install into your profile

```sh
nix profile add github:honsunrise/nsh-nix
```

### Use with `devenv`

`devenv.yaml`:

```yaml
inputs:
  nsh:
    url: github:honsunrise/nsh-nix
    inputs:
      nixpkgs:
        follows: nixpkgs
```

`devenv.nix`:

```nix
{ pkgs, inputs, ... }:
{
  packages = [
    inputs.nsh.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
```

Or via the overlay:

```nix
{ pkgs, inputs, ... }:
{
  overlays = [ inputs.nsh.overlays.default ];
  packages = [ pkgs.nsh ];
}
```

> [!NOTE]
> When using `follows: nixpkgs`, make sure your `nixpkgs` input provides Rust >= 1.97 (required by `longbridge/nsh`).

### Pin a specific upstream version or commit

Override the `nsh-src` input in your `flake.nix` or `devenv.yaml`:

```yaml
inputs:
  nsh:
    url: github:honsunrise/nsh-nix
    inputs:
      nsh-src:
        url: github:longbridge/nsh/v0.7.2
```

### Update upstream `nsh`

`flake.lock` is updated automatically once a day via GitHub Actions (`.github/workflows/update.yml`) whenever `longbridge/nsh` has new commits, or you can update manually:

```sh
nix flake update nsh-src
```

## Outputs

- `packages.<system>.default` / `packages.<system>.nsh` — builds and installs the `nsh` CLI binary (`x86_64-linux`, `aarch64-linux`, `aarch64-darwin`).
- `apps.<system>.default` / `apps.<system>.nsh` — runnable app entry for `nix run`.
- `overlays.default` — Nixpkgs overlay exposing `pkgs.nsh`.

## Notes

- This flake builds only the `nsh` CLI binary (`crates/nsh-cli`) from source; it does not bundle prebuilt platform runtimes (`runtime/`). Because the Nix store is read-only, `nsh component add` and `nsh update` cannot modify the installed store path. For TSX apps that require prebuilt native runtimes, set `NSH_RUNTIME` to a prebuilt runtime directory.
- `nixpkgs-unstable` (26.11) dropped `x86_64-darwin`, so supported flake systems are `x86_64-linux`, `aarch64-linux`, and `aarch64-darwin`.

## License

Apache-2.0 (see [LICENSE](LICENSE)).
