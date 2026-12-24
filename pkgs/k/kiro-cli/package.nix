{ lib, stdenv, fetchurl, autoPatchelfHook, glibc, zlib
, libx11, libxcomposite, libxdamage, libxext, libxfixes, libxrandr }:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  pname = "kiro-cli";
  inherit (info) version;

  # A null hash in meta.json means "unverified": flake.nix only builds
  # x86_64-linux, so aarch64-linux is never evaluated here. Reveal with
  # `nix-prefetch-url <url>` (or a failing build) before enabling it.
  srcs = lib.mapAttrs (_: s: fetchurl {
    url = lib.replaceStrings [ "{version}" ] [ version ] s.url;
    hash = if s.hash == null then lib.fakeHash else s.hash;
  }) info.sources;
in stdenv.mkDerivation {
  inherit pname version;

  src = srcs.${stdenv.hostPlatform.system} or (throw "Unsupported system: ${stdenv.hostPlatform.system}");

  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [
    glibc
    stdenv.cc.cc.lib
    zlib
    libx11
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxrandr
  ];

  sourceRoot = ".";

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin $out/lib/kiro-cli

    # The tarball extracts to a kirocli/ directory with binaries under bin/
    cp -r kirocli/. $out/lib/kiro-cli/

    # Symlink the binaries from the nested bin/ directory
    for bin in kiro-cli kiro-cli-chat kiro-cli-term; do
      if [ -f "$out/lib/kiro-cli/bin/$bin" ]; then
        chmod +x "$out/lib/kiro-cli/bin/$bin"
        ln -s "$out/lib/kiro-cli/bin/$bin" "$out/bin/$bin"
      fi
    done

    # Also provide 'kiro' convenience alias
    ln -s "$out/bin/kiro-cli" "$out/bin/kiro"

    runHook postInstall
  '';

  # Skip stripping pre-built binaries
  dontStrip = true;

  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    mainProgram = "kiro-cli";
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
