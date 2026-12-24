{ lib, stdenv, fetchurl, autoPatchelfHook, glibc }:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
in
stdenv.mkDerivation rec {
  pname = "retex";
  inherit (info) version;

  src = fetchurl {
    url = lib.replaceStrings [ "{version}" ] [ version ] info.sources.src.url;
    inherit (info.sources.src) hash;
  };

  sourceRoot = "retex-${version}-x86_64-linux";

  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [ glibc stdenv.cc.cc.lib ];

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 retex $out/bin/retex
    install -Dm644 retex.1 $out/share/man/man1/retex.1

    runHook postInstall
  '';

  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    mainProgram = "retex";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
