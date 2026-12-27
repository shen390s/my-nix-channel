{
  description = "Flake for some special packages";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    pyproject-nix = {
      url = "github:pyproject-nix/pyproject.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    uv2nix = {
      url = "github:pyproject-nix/uv2nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    pyproject-build-systems = {
      url = "github:pyproject-nix/build-system-pkgs";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    npm-lockfile-fix = {
      url = "github:jeslie0/npm-lockfile-fix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, flake-utils, uv2nix, pyproject-nix, pyproject-build-systems, npm-lockfile-fix }:
    let
      supportedSystems = [ "x86_64-linux" ];
    in
      flake-utils.lib.eachSystem supportedSystems (
        system: let
          pkgs = nixpkgs.legacyPackages.${system};
          xpkgs = import ./default.nix {
            inherit pkgs uv2nix pyproject-nix pyproject-build-systems;
            npm-lockfile-fix-pkg = npm-lockfile-fix.packages.${system}.default;
          };
        in rec {
          packages = xpkgs;
          # VM test of the NixOS module (needs KVM): nix build .#checks.x86_64-linux.pkg-mirror -L
          checks.pkg-mirror = import ./nixos/tests/pkg-mirror.nix {
            inherit pkgs;
            module = self.nixosModules.pkg-mirror;
          };
          defaultPackage = xpkgs.uem;
          devShells.default = pkgs.mkShell {
            nativeBuildInputs = xpkgs.uem.nativeBuildInputs;
          };

          devShell = self.devShells.${system}.default;
        }
      )
      // {
        # NixOS module for the package source mirror (sync timer + nginx), see nixos/pkg-mirror.nix
        nixosModules = rec {
          pkg-mirror = { lib, pkgs, ... }: {
            imports = [ ./nixos/pkg-mirror.nix ];
            services.pkg-mirror.package = lib.mkDefault self.packages.${pkgs.stdenv.hostPlatform.system}.pkg-mirror;
          };
          # the upgrade server (builds newer versions, publishes upgrades.json), see nixos/pkg-upgrade.nix
          pkg-upgrade = { lib, pkgs, ... }: {
            imports = [ ./nixos/pkg-upgrade.nix ];
            services.pkg-upgrade.package = lib.mkDefault self.packages.${pkgs.stdenv.hostPlatform.system}.pkg-mirror;
          };
          default = pkg-mirror;
        };
      };
}
