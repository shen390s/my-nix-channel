{ lib, buildNpmPackage, fetchFromGitHub, nodejs_22, makeWrapper }:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  s = info.sources.src;
  at = lib.replaceStrings [ "{version}" ] [ info.version ];
in
buildNpmPackage rec {
  pname = "claude-agent-acp";
  inherit (info) version;

  src = fetchFromGitHub {
    inherit (s) owner repo hash;
    rev = at s.rev;
  };

  inherit (info.depHashes) npmDepsHash;

  nodejs = nodejs_22;

  nativeBuildInputs = [ makeWrapper ];

  npmBuildScript = "build";

  dontNpmInstall = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/{lib/claude-agent-acp,bin}
    cp -r dist package.json node_modules $out/lib/claude-agent-acp/
    makeWrapper ${nodejs}/bin/node $out/bin/claude-agent-acp \
      --add-flags "$out/lib/claude-agent-acp/dist/index.js"
    runHook postInstall
  '';

  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    mainProgram = "claude-agent-acp";
    platforms = lib.platforms.unix;
  };
}
