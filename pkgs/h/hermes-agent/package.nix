{
  lib,
  stdenv,
  callPackage,
  fetchFromGitHub,
  patchelf,
  uv2nix,
  pyproject-nix,
  pyproject-build-systems,
  # still passed by default.nix; upstream no longer needs it (1.1.x)
  npm-lockfile-fix ? null,
}:
let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  s = info.sources.src;
  at = lib.replaceStrings [ "{version}" ] [ info.version ];

  src = fetchFromGitHub {
    inherit (s) owner repo hash;
    rev = at s.rev;
  };

  # Mirrors upstream nix/packages.nix (flake-parts, so not callable directly):
  # pm/lock.json pins become derivations, then the `full` variant is built.
  # pm-packages.nix patches patchelf with NixOS/patchelf#672 (the LOAD-overlap
  # fix); patchelf >= 0.19.3 already contains it, and the patch then refuses to
  # apply. Hand it a patchelf whose overrideAttrs is a no-op in that case.
  patchelf' =
    if lib.versionAtLeast patchelf.version "0.19.3"
    then patchelf // { overrideAttrs = _: patchelf; }
    else patchelf;
  pmPackages = lib.filterAttrs (_: lib.isDerivation) (
    callPackage "${src}/nix/pm-packages.nix" { patchelf = patchelf'; }
  );

  minimal = callPackage "${src}/nix/hermes-agent.nix" {
    inherit uv2nix pyproject-nix pyproject-build-systems pmPackages;
    inherit (info) version;
    rev = at s.rev;
    extraDependencyGroups = [ ];
  };
in
  # upstream's `default` (= full): every platform-portable optional integration
  minimal.override {
    defaultDependencyGroups = [
      "anthropic"
      "azure-identity"
      "bedrock"
      "daytona"
      "edge-tts"
      "exa"
      "fal"
      "feishu"
      "firecrawl"
      "messaging"
      "modal"
      "parallel-web"
      "tts-premium"
      "vercel"
      "voice"
    ] ++ lib.optionals stdenv.hostPlatform.isLinux [ "matrix" "matrix-e2ee" ];
  }
