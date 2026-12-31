{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  aws-lc,
  oniguruma,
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
  # rustPlatform's cargo hook forces system libraries (AWS_LC_SYS_USE_SYSTEM,
  # RUSTONIG_SYSTEM_LIBONIG), so aws-lc-sys and onig_sys need them as inputs
  buildInputs = [ aws-lc oniguruma dbus openssl ];

  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    mainProgram = "codewhale";
  };
}
