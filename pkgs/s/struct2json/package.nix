{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  pkgs,
}:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  s = info.sources.src;
  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    platforms = lib.platforms.unix;
  };
  pname = "struct2json";
  inherit (info) version;
in
stdenv.mkDerivation (finalAttrs: {
  pname = pname;
  version = version;
                 
  src = fetchFromGitHub {
    inherit (s) owner repo rev hash;
  };

  nativeBuildInputs = [
    pkgs.meson
    pkgs.ninja
    pkgs.pkgconf
  ];

  inherit meta;
})
