{
  lib,
  stdenvNoCC,
  makeWrapper,
  python3,
  curl,
  git,
  nix,
  coreutils,
  cacert,
  attic-client, # pkg-upgrade pushes built outputs to an Attic cache
}:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  root = ../../..;
in
stdenvNoCC.mkDerivation {
  pname = "pkg-mirror";
  inherit (info) version;

  # The tools (pkg-mirror, pkg-upgrade, pkg-update: the first two import the third) and a snapshot of every
  # meta.json. The snapshot is the package list used when neither --repo nor --git is
  # given; the NixOS module normally points --git at the repository instead.
  src = lib.fileset.toSource {
    inherit root;
    fileset = lib.fileset.unions [
      (root + "/tools/pkg-mirror")
      (root + "/tools/pkg-upgrade")
      (root + "/tools/pkg-update")
      (lib.fileset.fileFilter (file: file.name == "meta.json") (root + "/pkgs"))
    ];
  };

  # python3 here lets patchShebangs rewrite `#!/usr/bin/env python3`
  nativeBuildInputs = [ makeWrapper python3 ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    share=$out/share/pkg-mirror
    mkdir -p $share $out/bin
    cp -r tools pkgs $share/
    chmod +x $share/tools/pkg-mirror $share/tools/pkg-upgrade $share/tools/pkg-update
    patchShebangs $share/tools

    for tool in pkg-mirror pkg-upgrade pkg-update; do
      makeWrapper $share/tools/$tool $out/bin/$tool \
        --prefix PATH : ${lib.makeBinPath [ python3 curl git nix coreutils attic-client ]} \
        --set-default SSL_CERT_FILE ${cacert}/etc/ssl/certs/ca-bundle.crt \
        --set-default GIT_SSL_CAINFO ${cacert}/etc/ssl/certs/ca-bundle.crt
    done

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    $out/bin/pkg-mirror --help > /dev/null
    $out/bin/pkg-upgrade --help > /dev/null
    test -n "$($out/bin/pkg-update --list)"
  '';

  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    mainProgram = "pkg-mirror";
    platforms = lib.platforms.linux;
  };
}
