{ lib, buildNpmPackage, fetchurl, makeWrapper, pm2 }:

buildNpmPackage rec {
  pname = "openwolf";
  version = "2.5.2";

  src = fetchurl {
    url = "https://registry.npmjs.org/openwolf/-/openwolf-${version}.tgz";
    hash = "sha512-UVHARmFaYoqXJoEIgohmOTCHI8uiPJVEISZyLVrgsQIw4xqDK/uD61B6xJbJx8cn/XOauPincXrSTH4AvKfGxw==";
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

  npmDepsHash = "sha256-dmXdBpRnDCPTfhUIC2iBZwXK6B3020uRM3KKBwkPSfk=";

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
    description = "Context management middleware for AI coding assistants - the second brain for Claude Code and others";
    homepage = "https://github.com/cytostack/openwolf";
    license = lib.licenses.agpl3Only;
    mainProgram = "openwolf";
    platforms = lib.platforms.linux;
  };
}
