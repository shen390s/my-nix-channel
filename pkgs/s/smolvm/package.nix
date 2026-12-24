{
  lib,
  stdenv,
  fetchurl,
  makeWrapper,
  patchelf,
  gcc-unwrapped,
  bzip2,
  # Runtime tools smolvm shells out to on the host.
  crun,
  jq,
  e2fsprogs,
  util-linux,
  gzip,
  gnutar,
  coreutils,
}:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  inherit (info) version;

  roots = {
    x86_64-linux = "smolvm-${version}-linux-x86_64";
    aarch64-linux = "smolvm-${version}-linux-arm64";
    aarch64-darwin = "smolvm-${version}-darwin-arm64";
  };

  releases = lib.mapAttrs (system: s: {
    url = lib.replaceStrings [ "{version}" ] [ version ] s.url;
    root = roots.${system};
    inherit (s) hash;
  }) info.sources;

  release =
    releases.${stdenv.hostPlatform.system}
      or (throw "smolvm release tarball is not available for ${stdenv.hostPlatform.system}");

  linuxRpath = lib.makeLibraryPath [
    gcc-unwrapped.lib
    bzip2
  ];

  runtimeDeps =
    [ jq gzip gnutar coreutils ]
    ++ lib.optionals stdenv.hostPlatform.isLinux [ crun e2fsprogs util-linux ];
in
stdenv.mkDerivation {
  pname = "smolvm";
  inherit version;

  src = fetchurl {
    inherit (release) url;
    inherit (release) hash;
  };

  sourceRoot = release.root;

  nativeBuildInputs =
    [ makeWrapper ]
    ++ lib.optionals stdenv.hostPlatform.isLinux [ patchelf ];

  dontPatchELF = true;
  dontPatchShebangs = true;
  dontStrip = true;
  # agent-rootfs ships /etc/mtab -> /proc/mounts (valid only at runtime in the guest)
  dontCheckForBrokenSymlinks = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/libexec/smolvm $out/bin
    cp -R . $out/libexec/smolvm/
    chmod +x $out/libexec/smolvm/smolvm $out/libexec/smolvm/smolvm-bin
    patchShebangs $out/libexec/smolvm/smolvm
  '' + lib.optionalString stdenv.hostPlatform.isLinux ''
    patchelf --set-interpreter ${stdenv.cc.bintools.dynamicLinker} \
      --set-rpath '$ORIGIN/lib:${linuxRpath}' \
      $out/libexec/smolvm/smolvm-bin

    for library in $out/libexec/smolvm/lib/*.so*; do
      if patchelf --print-needed "$library" >/dev/null 2>&1; then
        patchelf --set-rpath '$ORIGIN:${linuxRpath}' "$library"
      fi
    done
  '' + ''
    makeWrapper $out/libexec/smolvm/smolvm $out/bin/smolvm \
      --set-default SMOLVM_AGENT_ROOTFS $out/libexec/smolvm/agent-rootfs \
      --prefix PATH : ${lib.makeBinPath runtimeDeps}

    runHook postInstall
  '';

  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    platforms = builtins.attrNames releases;
    mainProgram = "smolvm";
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
