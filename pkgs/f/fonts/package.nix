{
  lib,
  stdenv,
  fetchurl,
}:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  s = info.sources.src;
in
stdenv.mkDerivation {
  pname = "my-ttf-fonts";
  inherit (info) version;

  src = fetchurl {
    url = lib.replaceStrings [ "{version}" ] [ info.version ] s.url;
    inherit (s) hash;
  };

  unpackPhase = ''
    tar -zxf $src
  '';

  dontBuild = true;

  installPhase = ''
    mkdir -p $out/share/fonts/truetype
    _fontdir="fonts"
    if [ -d $_fontdir/fonts/truetype ]; then
      cp -r $_fontdir/fonts/truetype/*.ttf $out/share/fonts/truetype/ 2>/dev/null || true
      cp -r $_fontdir/fonts/truetype/*.ttc $out/share/fonts/truetype/ 2>/dev/null || true
    fi
  '';

  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    platforms = lib.platforms.unix;
  };
}
