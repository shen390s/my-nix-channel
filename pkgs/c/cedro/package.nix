# cedro.nix
{
  lib,
  stdenv,
  fetchFromGitHub,
  zip,
  ...
}:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  s = info.sources.src;
in
stdenv.mkDerivation {
  pname = "cedro";
  inherit (info) version;

  src = fetchFromGitHub {
    inherit (s) owner repo rev;
    sha256 = s.hash;
  };

  nativeBuildInputs = [ 
    zip
  ];

  installPhase = ''
     mkdir -p $out/bin
     cp bin/* $out/bin
  '';
}
