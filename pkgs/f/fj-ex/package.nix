{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  openssl,
  libgit2,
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
  # rustPlatform sets LIBGIT2_NO_VENDOR, so libgit2-sys needs the system libgit2
  buildInputs = [ openssl libgit2 ];

  doCheck = false;

  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    mainProgram = "fj-ex";
    platforms = lib.platforms.linux;
  };
}
