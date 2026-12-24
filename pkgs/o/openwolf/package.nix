{ lib, buildNpmPackage, fetchurl, makeWrapper, pm2 }:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  s = info.sources.src;
in
buildNpmPackage rec {
  pname = "openwolf";
  inherit (info) version;

  src = fetchurl {
    url = lib.replaceStrings [ "{version}" ] [ version ] s.url;
    inherit (s) hash;
  };

  sourceRoot = ".";
  unpackPhase = ''
    mkdir -p $sourceRoot
    tar xzf $src --strip-components=1 -C $sourceRoot
  '';

  postPatch = ''
    cp ${./package-lock.json} package-lock.json
    cp ${./package.json} package.json
  '';

  inherit (info.depHashes) npmDepsHash;

  dontNpmBuild = true;

  nativeBuildInputs = [ makeWrapper ];
  buildInputs = [ pm2 ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib/node_modules/openwolf
    cp -r dist src/templates package.json node_modules $out/lib/node_modules/openwolf/

    mkdir -p $out/bin
    chmod +x $out/lib/node_modules/openwolf/dist/bin/openwolf.js
    makeWrapper $out/lib/node_modules/openwolf/dist/bin/openwolf.js $out/bin/openwolf \
      --prefix PATH : ${pm2}/bin

    runHook postInstall
  '';

  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    mainProgram = "openwolf";
    platforms = lib.platforms.linux;
  };
}
