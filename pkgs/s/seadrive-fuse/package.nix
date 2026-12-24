{
  lib,
  stdenv,
  fetchFromGitHub,
  autoreconfHook,
  pkg-config,
  vala,
  intltool,
  libtool,
  python3,
  glib,
  fetchurl,
  libsearpc,
  jansson,
  libevent,
  curl,
  openssl,
  sqlite,
  libuuid,
  libwebsockets,
  zlib,
  libargon2,
  ...
}:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  s = info.sources.src;
  at = lib.replaceStrings [ "{version}" ] [ info.version ];
  # SeaDrive only speaks the FUSE 2.6 API (FUSE_USE_VERSION 26, upstream issue
  # "Port to fuse3" #30), and nixpkgs dropped fuse2 (26.11: `fuse` is fuse3).
  # Build a private libfuse2: library + headers only. --disable-util skips
  # fusermount/mount.fuse (no setuid install in the sandbox) and the
  # ulockmgr_server closefrom() clash with glibc >= 2.34. Without fusermount
  # the library can only mount as root, so run seadrive as root (allow_other).
  libfuse2 = stdenv.mkDerivation rec {
    pname = "libfuse2";
    version = "2.9.9";
    src = fetchurl {
      inherit (info.sources.libfuse2) url hash;
    };
    configureFlags = [ "--disable-util" "--disable-example" ];
    meta.license = lib.licenses.lgpl2Only;
  };
in
stdenv.mkDerivation rec {
  pname = "seadrive-fuse";
  inherit (info) version;

  src = fetchFromGitHub {
    inherit (s) owner repo hash;
    rev = at s.rev;
  };

  nativeBuildInputs = [
    autoreconfHook
    pkg-config
    vala
    intltool
    libtool
    python3
  ];

  buildInputs = [
    glib
    libfuse2
    libsearpc
    jansson
    libevent
    curl
    openssl
    sqlite
    libuuid
    libwebsockets
    zlib
    libargon2
  ];

  doCheck = false;

  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    mainProgram = "seadrive";
    platforms = lib.platforms.linux;
  };
}
