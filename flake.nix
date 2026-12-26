{
  description = "Nix flake packaging the Native Shell (nsh) CLI";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nsh-src = {
      url = "github:longbridge/nsh/v0.11.1";
      flake = false;
    };
    nsh-dev-src = {
      url = "github:longbridge/nsh";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nsh-src,
      nsh-dev-src,
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      formatDate =
        date:
        "${builtins.substring 0 4 date}-${builtins.substring 4 2 date}-${builtins.substring 6 2 date}";

      mkNsh =
        {
          pkgs,
          src,
          dev ? false,
        }:
        let
          cargoToml = builtins.fromTOML (builtins.readFile "${src}/Cargo.toml");
          cliCargoToml = builtins.fromTOML (builtins.readFile "${src}/crates/nsh-cli/Cargo.toml");
          baseVersion = cargoToml.workspace.package.version;
          gitRev = src.rev or null;
          shortRev = if gitRev != null then builtins.substring 0 7 gitRev else "dirty";
          commitDate = if src ? lastModifiedDate then formatDate src.lastModifiedDate else "1970-01-01";
          version = if dev then "${baseVersion}-${commitDate}-${shortRev}" else baseVersion;
        in
        pkgs.callPackage (
          {
            doCheck ? true,
            git,
            lib,
            oniguruma,
            pkg-config,
            rustPlatform,
            stdenv,
            versionCheckHook,
            zstd,
          }:
          rustPlatform.buildRustPackage (
            {
              pname = if dev then "nsh-dev" else "nsh";
              inherit version src doCheck;

              cargoLock.lockFile = "${src}/Cargo.lock";

              nativeBuildInputs = [
                pkg-config
                rustPlatform.bindgenHook
              ];

              buildInputs = [
                oniguruma
                zstd
              ];

              nativeCheckInputs = [
                git
              ];

              env = {
                RUSTONIG_SYSTEM_LIBONIG = true;
                ZSTD_SYS_USE_PKG_CONFIG = true;
              }
              // lib.optionalAttrs dev (
                {
                  NSH_CHANNEL = "nightly";
                }
                // lib.optionalAttrs (src ? lastModified) {
                  SOURCE_DATE_EPOCH = toString src.lastModified;
                }
              );

              cargoBuildFlags = [
                "--package"
                "nsh-cli"
              ];

              cargoTestFlags = [
                "--package"
                "nsh-cli"
              ];

              checkFlags = [
                # Requires network access to download the native TypeScript compiler from npm.
                "--skip=check::check_keeps_t_permissive_without_locales"
                "--skip=check::check_typechecks_translations_from_locales"
                # Flake source archives omit `.git`, so the workspace root is not a git checkout.
                "--skip=command_tests::the_tests_own_binary_sits_in_the_checkouts_target"
              ];

              # Sandbox tests invoke `cargo` and `git` against temporary fixtures.
              # Run tests serially to avoid Linux ETXTBSY races when parallel
              # integration tests create and exec temporary helper scripts.
              dontUseCargoParallelTests = true;
              preCheck = ''
                export HOME="$TMPDIR"
              ''
              + lib.optionalString stdenv.hostPlatform.isDarwin ''
                # nsh's macOS tests shell out to ditto, sips, iconutil and unzip;
                # the pure build PATH omits /usr/bin. Restore it afterwards so the
                # fixup hooks keep using nixpkgs' GNU find/sort/cut.
                nshSavedPATH="$PATH"
                export PATH="/usr/bin:$PATH"
              '';

              postCheck = lib.optionalString stdenv.hostPlatform.isDarwin ''
                export PATH="$nshSavedPATH"
              '';

              doInstallCheck = true;

              # Stamp the upstream source revision in sandboxed builds where `.git` is absent.
              postPatch = lib.optionalString (gitRev != null) ''
                printf '{"git":{"sha1":"%s"}}\n' ${lib.escapeShellArg gitRev} > crates/nsh-cli/.cargo_vcs_info.json
              '';

              meta = {
                description = cliCargoToml.package.description;
                homepage = cargoToml.workspace.package.homepage;
                license = lib.licenses.asl20;
                mainProgram = "nsh";
                platforms = lib.platforms.unix;
              };
            }
            // (
              if dev then
                {
                  installCheckPhase =
                    let
                      expected =
                        if gitRev != null && src ? lastModifiedDate then
                          "nsh ${baseVersion} (${shortRev} nightly ${commitDate})"
                        else
                          null;
                    in
                    ''
                      runHook preInstallCheck
                      versionOutput="$("$out/bin/nsh" --version)"
                      echo "$versionOutput"
                      ${
                        if expected != null then
                          ''
                            if [[ "$versionOutput" != ${lib.escapeShellArg expected} ]]; then
                              echo "expected ${lib.escapeShellArg expected}, got: $versionOutput" >&2
                              exit 1
                            fi
                          ''
                        else
                          ''
                            if [[ "$versionOutput" != "nsh ${baseVersion} ("*" nightly "*")" ]]; then
                              echo "unexpected nsh-dev --version output: $versionOutput" >&2
                              exit 1
                            fi
                          ''
                      }
                      runHook postInstallCheck
                    '';
                }
              else
                {
                  nativeInstallCheckInputs = [
                    versionCheckHook
                  ];
                }
            )
          )
        ) { };
    in
    {
      packages = forAllSystems (pkgs: rec {
        nsh = mkNsh {
          inherit pkgs;
          src = nsh-src;
        };
        nsh-dev = mkNsh {
          inherit pkgs;
          src = nsh-dev-src;
          dev = true;
        };
        default = nsh;
      });

      apps = forAllSystems (
        pkgs:
        let
          system = pkgs.stdenv.hostPlatform.system;
          mkApp = pkg: {
            type = "app";
            program = nixpkgs.lib.getExe pkg;
            meta = pkg.meta;
          };
        in
        rec {
          nsh = mkApp self.packages.${system}.nsh;
          nsh-dev = mkApp self.packages.${system}.nsh-dev;
          default = nsh;
        }
      );

      overlays.default = final: _prev: {
        nsh = mkNsh {
          pkgs = final;
          src = nsh-src;
        };
        nsh-dev = mkNsh {
          pkgs = final;
          src = nsh-dev-src;
          dev = true;
        };
      };

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
