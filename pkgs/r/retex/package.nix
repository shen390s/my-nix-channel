{ lib, stdenv, fetchurl, autoPatchelfHook, glibc }:

stdenv.mkDerivation rec {
  pname = "retex";
  version = "2.11.0";

  src = fetchurl {
    url = "https://gitlab.com/api/v4/projects/87761629/packages/generic/retex/${version}/retex-${version}-x86_64-linux.tar.gz";
    hash = "sha256-4XTUjuEYVMIui3euww4gOxagiSsXrljFpaYrRiHT4pI=";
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
    description = "LuaLaTeX-compatible TeX engine written in Rust";
    homepage = "https://gitlab.com/severin-lemaignan/retex";
    license = lib.licenses.cc0;
    mainProgram = "retex";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
