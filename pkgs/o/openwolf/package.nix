{ lib, buildNpmPackage, fetchurl, makeWrapper, pm2 }:

buildNpmPackage rec {
  pname = "openwolf";
  version = "2.5.0";

  src = fetchurl {
    url = "https://registry.npmjs.org/openwolf/-/openwolf-${version}.tgz";
    hash = "sha512-PslCmYpk8zszbVWV1bKLMFdK70Ldwl1Elfyfen0xkuQERKgbN/R6Oht6Q2PdPLr+YNHxZbuqpAgIdpMOIyDV0Q==";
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

  npmDepsHash = "sha256-IOnZERYkL6tyiX6RFU05PT98IoBBP4UJtjT47AwjTc0=";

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
