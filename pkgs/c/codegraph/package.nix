{ lib, stdenv, fetchurl, autoPatchelfHook, glibc }:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  pname = "codegraph";
  inherit (info) version;

  srcs = lib.mapAttrs (_: s: fetchurl {
    url = lib.replaceStrings [ "{version}" ] [ version ] s.url;
    inherit (s) hash;
  }) info.sources;
in stdenv.mkDerivation {
  inherit pname version;

  src = srcs.${stdenv.hostPlatform.system} or (throw "Unsupported system: ${stdenv.hostPlatform.system}");

  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [ glibc stdenv.cc.cc.lib ];

  sourceRoot = ".";

  installPhase = ''
    runHook preInstall
    mkdir -p $out/{bin,lib/codegraph}
    cp -r codegraph-linux-*/. $out/lib/codegraph/
    cat > $out/bin/codegraph <<EOF
    #!/bin/sh
    exec $out/lib/codegraph/node $out/lib/codegraph/lib/dist/bin/codegraph.js "\$@"
    EOF
    chmod +x $out/bin/codegraph
    runHook postInstall
  '';

  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    mainProgram = "codegraph";
    platforms = [ "x86_64-linux" "aarch64-linux" ];
  };
}
