# nsh-nix

Unofficial Nix flake packaging the [Native Shell (`nsh`)](https://github.com/longbridge/nsh) CLI for `x86_64-linux`, `aarch64-linux`, and `aarch64-darwin`.

> [!NOTE]
> Upstream Nix packaging ([longbridge/nsh#3623](https://github.com/longbridge/nsh/pull/3623)) is currently deferred. This repository provides a standalone flake tracking `longbridge/nsh` in the meantime, and will be archived once official Nix flake support lands upstream.

## Usage

### Run directly

```sh
# Latest official release
nix run github:honsunrise/nsh-nix -- --version

# Development build from longbridge/nsh main
nix run github:honsunrise/nsh-nix#nsh-dev -- --version
```

### Install into your profile

```sh
nix profile add github:honsunrise/nsh-nix
# Or the development build:
nix profile add github:honsunrise/nsh-nix#nsh-dev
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
    # Or `.nsh-dev` for the latest commit on `longbridge/nsh` main
  ];
}
```

Or via the overlay:

```nix
{ pkgs, inputs, ... }:
{
  overlays = [ inputs.nsh.overlays.default ];
  packages = [ pkgs.nsh ]; # or pkgs.nsh-dev
}
```

> [!NOTE]
> When using `follows: nixpkgs`, make sure your `nixpkgs` input provides Rust >= 1.97 (required by `longbridge/nsh`).

### Skip tests

Both `nsh` and `nsh-dev` run `cargo test` by default (`doCheck = true`). To skip tests in downstream Nix expressions:

```nix
pkgs.nsh.override { doCheck = false; }
# or: pkgs.nsh-dev.override { doCheck = false; }
```

### Pin a specific upstream version or commit

Override the `nsh-src` input in your `flake.nix` or `devenv.yaml`:

```yaml
inputs:
  nsh:
    url: github:honsunrise/nsh-nix
    inputs:
      nsh-src:
        url: github:longbridge/nsh/v0.10.0
```

### Update upstream `nsh`

GitHub Actions (`.github/workflows/update.yml`) runs hourly:

- `nsh-src` (`nsh` / `default`) stays pinned to the latest official GitHub release tag of `longbridge/nsh` and only updates when a new release is published.
- `nsh-dev-src` (`nsh-dev`) tracks `longbridge/nsh` `main` and updates hourly whenever new commits land.

To update manually:

```sh
nix flake update nsh-dev-src
```

## Outputs

- `packages.<system>.default` / `packages.<system>.nsh` — latest official release of the `nsh` CLI binary (`x86_64-linux`, `aarch64-linux`, `aarch64-darwin`).
- `packages.<system>.nsh-dev` — development build of the `nsh` CLI binary from `longbridge/nsh` `main` (`NSH_CHANNEL=nightly`).
- `apps.<system>.default` / `apps.<system>.nsh` / `apps.<system>.nsh-dev` — runnable app entries for `nix run`.
- `overlays.default` — Nixpkgs overlay exposing `pkgs.nsh` and `pkgs.nsh-dev`.

## Notes

- This flake builds only the `nsh` CLI binary (`crates/nsh-cli`) from source; it does not bundle prebuilt platform runtimes (`runtime/`). Because the Nix store is read-only, `nsh component add` and `nsh update` cannot modify the installed store path. For TSX apps that require prebuilt native runtimes, set `NSH_RUNTIME` to a prebuilt runtime directory.
- `nixpkgs-unstable` (26.11) dropped `x86_64-darwin`, so supported flake systems are `x86_64-linux`, `aarch64-linux`, and `aarch64-darwin`.

## License

Apache-2.0 (see [LICENSE](LICENSE)).
