{ lib, stdenv, fetchurl, makeBinaryWrapper, autoPatchelfHook
, procps, ripgrep, bubblewrap, socat
}:

# Claude Code's native (Bun-compiled) binary, as packaged by
# https://github.com/sadjow/claude-code-nix, with version and hashes in meta.json
# so pkg-update and the upgrade server track it ("claude-code" source kind:
# https://downloads.claude.ai/claude-code-releases/latest).
let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  inherit (info) version;

  srcs = lib.mapAttrs (_: s: fetchurl {
    url = lib.replaceStrings [ "{version}" ] [ version ] s.url;
    hash = if s.hash == null then lib.fakeHash else s.hash;
  }) info.sources;
in stdenv.mkDerivation {
  pname = "claude-code";
  inherit version;

  src = srcs.${stdenv.hostPlatform.system} or (throw "Unsupported system: ${stdenv.hostPlatform.system}");

  dontUnpack = true;
  # Stripping corrupts the embedded Bun trailer.
  dontStrip = true;

  nativeBuildInputs = [ makeBinaryWrapper autoPatchelfHook ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    install -m755 $src $out/bin/.claude-unwrapped
    makeBinaryWrapper $out/bin/.claude-unwrapped $out/bin/claude \
      --inherit-argv0 \
      --set DISABLE_AUTOUPDATER 1 \
      --set DISABLE_INSTALLATION_CHECKS 1 \
      --set USE_BUILTIN_RIPGREP 0 \
      --prefix PATH : ${lib.makeBinPath [ procps ripgrep bubblewrap socat ]}
    runHook postInstall
  '';

  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "claude";
    platforms = [ "x86_64-linux" "aarch64-linux" ];
  };
}
