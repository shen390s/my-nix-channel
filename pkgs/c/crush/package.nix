{ lib, stdenv, fetchurl }:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  inherit (info) version;
  pname = "crush";

  mkSrc = s: fetchurl {
    url = lib.replaceStrings [ "{version}" ] [ version ] s.url;
    inherit (s) hash;
  };
  srcs = {
    x86_64-linux = mkSrc info.sources.x86_64-linux;
    aarch64-linux = mkSrc info.sources.aarch64-linux;
  };
in stdenv.mkDerivation {
  inherit pname version;

  src = srcs.${stdenv.hostPlatform.system} or (throw "Unsupported system: ${stdenv.hostPlatform.system}");

  sourceRoot = ".";

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 crush_${version}_Linux_*/crush $out/bin/crush

    # Shell completions
    install -Dm644 crush_${version}_Linux_*/completions/crush.bash $out/share/bash-completion/completions/crush
    install -Dm644 crush_${version}_Linux_*/completions/crush.zsh $out/share/zsh/site-functions/_crush
    install -Dm644 crush_${version}_Linux_*/completions/crush.fish $out/share/fish/vendor_completions.d/crush.fish

    # Manpage
    install -Dm644 crush_${version}_Linux_*/manpages/crush.1.gz $out/share/man/man1/crush.1.gz

    runHook postInstall
  '';

  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    mainProgram = "crush";
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
