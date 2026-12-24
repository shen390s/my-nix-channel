{
  lib,
  stdenv,
  makeWrapper,
  callPackage,
  fetchFromGitHub,
  python312,
  electron,
  ripgrep,
  git,
  openssh,
  ffmpeg,
  wl-clipboard,
  xclip,
  cage,
  uv2nix,
  pyproject-nix,
  pyproject-build-systems,
  npm-lockfile-fix,
}:
let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  s = info.sources.src;
  at = lib.replaceStrings [ "{version}" ] [ info.version ];

  src = fetchFromGitHub {
    inherit (s) owner repo hash;
    rev = at s.rev;
  };

  # tirith is an optional security scanner that auto-downloads itself at runtime
  # if not found on PATH; provide a stub so the nix package builds cleanly.
  tirith = stdenv.mkDerivation {
    pname = "tirith-stub";
    version = "0";
    dontUnpack = true;
    installPhase = "mkdir -p $out/bin";
  };
in
  callPackage "${src}/nix/hermes-agent.nix" {
    inherit
      lib
      stdenv
      makeWrapper
      callPackage
      python312
      electron
      ripgrep
      git
      openssh
      ffmpeg
      wl-clipboard
      xclip
      cage
      tirith
      uv2nix
      pyproject-nix
      pyproject-build-systems
      npm-lockfile-fix
      ;
  }
