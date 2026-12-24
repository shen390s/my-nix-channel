{
  lib,
  stdenv,
  fetchFromGitHub,
  pkgs,
  ...
}:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  s = info.sources.src;
in
stdenv.mkDerivation {
  pname = "capnpc";
  inherit (info) version;

  src = fetchFromGitHub {
    inherit (s) owner repo rev;
    sha256 = s.hash;
  };

  nativeBuildInputs = [
    pkgs.cmake
    pkgs.ninja
    pkgs.capnproto
  ];

  preConfigure = ''
     cp "$src/CMakePresets.json" .
  '';
  
  configurePhase = ''
      cmake --preset=ci-linux_x86_64 -DBUILD_TESTING=OFF -DCMAKE_BUILD_TYPE=Debug -DCMAKE_INSTALL_PREFIX=$out
  '';
  
  buildPhase = ''
      cmake --build --preset=ci-tests
  '';           

  installPhase = ''
      cmake --install build
  '';
}
