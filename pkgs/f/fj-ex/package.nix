{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  openssl,
}:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  s = info.sources.src;
  at = lib.replaceStrings [ "{version}" ] [ info.version ];
in
rustPlatform.buildRustPackage {
  pname = "fj-ex";
  inherit (info) version;

  src = fetchFromGitHub {
    inherit (s) owner repo hash;
    rev = at s.rev;
  };

  inherit (info.depHashes) cargoHash;

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ openssl ];

  doCheck = false;

  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    mainProgram = "fj-ex";
    platforms = lib.platforms.linux;
  };
}
