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
  fuse,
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
    fuse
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
