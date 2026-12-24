{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  makeWrapper,
  wrapGAppsHook3,
  webkitgtk_4_1,
  gtk3,
  gdk-pixbuf,
  cairo,
  glib,
  dbus,
  libsoup_3,
  zlib,
  xz,
  openssl,
  libsecret,
}:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
in
stdenv.mkDerivation rec {
  pname = "solomd";
  inherit (info) version;

  src = fetchurl {
    url = lib.replaceStrings [ "{version}" ] [ version ] info.sources.src.url;
    inherit (info.sources.src) hash;
  };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    makeWrapper
    wrapGAppsHook3
  ];

  buildInputs = [
    webkitgtk_4_1
    gtk3
    gdk-pixbuf
    cairo
    glib
    dbus
    libsoup_3
    zlib
    xz
    openssl
    libsecret
    stdenv.cc.cc.lib
  ];

  unpackPhase = ''
    dpkg-deb -x $src .
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin $out/lib/solomd $out/share

    # Install main binary and MCP server
    install -m755 usr/bin/SoloMD $out/lib/solomd/SoloMD
    install -m755 usr/bin/solomd-mcp $out/bin/solomd-mcp

    # Install resources
    cp -r usr/lib/SoloMD/* $out/lib/solomd/ 2>/dev/null || true

    # Install desktop file and icons
    cp -r usr/share/* $out/share/

    # Fix desktop file
    substituteInPlace $out/share/applications/SoloMD.desktop \
      --replace-warn 'Exec=SoloMD' "Exec=$out/bin/solomd"

    # Create wrapper
    makeWrapper $out/lib/solomd/SoloMD $out/bin/solomd \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath buildInputs}"

    runHook postInstall
  '';

  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    mainProgram = "solomd";
    platforms = [ "x86_64-linux" ];
  };
}
