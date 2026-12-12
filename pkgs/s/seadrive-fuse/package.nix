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
      url = "https://github.com/libfuse/libfuse/releases/download/fuse-${version}/fuse-${version}.tar.gz";
      hash = "sha256-0OadXWCMwi/0hDeRrQl/VU3TJUDdyb7XY4zG/qfBtLU=";
    };
    configureFlags = [ "--disable-util" "--disable-example" ];
    meta.license = lib.licenses.lgpl2Only;
  };
in
stdenv.mkDerivation rec {
  pname = "seadrive-fuse";
  version = "3.0.28";

  src = fetchFromGitHub {
    owner = "haiwen";
    repo = "seadrive-fuse";
    rev = "v${version}";
    hash = "sha256-tSwvfM6TNl7UfyWCtVoFLJvwx+/aXjwGF7RC97S1teI=";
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
    description = "SeaDrive daemon with FUSE interface for Seafile";
    homepage = "https://github.com/haiwen/seadrive-fuse";
    license = lib.licenses.agpl3Only;
    mainProgram = "seadrive";
    platforms = lib.platforms.linux;
  };
}
