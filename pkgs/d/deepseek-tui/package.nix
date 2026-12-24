{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  dbus,
  openssl,
}:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  s = info.sources.src;
  at = lib.replaceStrings [ "{version}" ] [ info.version ];
in
rustPlatform.buildRustPackage {
  pname = "codewhale";
  inherit (info) version;

  src = fetchFromGitHub {
    inherit (s) owner repo hash;
    rev = at s.rev;
  };

  cargoHash =
    if info.depHashes.cargoHash == null then lib.fakeHash else info.depHashes.cargoHash;

  doCheck = false;

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ dbus openssl ];

  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    mainProgram = "codewhale";
  };
}
