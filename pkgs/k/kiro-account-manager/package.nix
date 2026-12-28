{ lib
, rustPlatform
, fetchFromGitHub
, buildNpmPackage
, makeWrapper
, pkg-config
, openssl
, glib
, gtk3
, libsoup_3
, webkitgtk_4_1
, dbus
, libayatana-appindicator
, sqlite
}:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  s = info.sources.src;
  pname = "kiro-account-manager";
  inherit (info) version;

  src = fetchFromGitHub {
    inherit (s) owner repo hash;
    rev = lib.replaceStrings [ "{version}" ] [ version ] s.rev;
  };

  frontend = buildNpmPackage {
    pname = "${pname}-frontend";
    inherit version src;

    postPatch = ''
      cp ${./package-lock.json} package-lock.json
    '';

    inherit (info.depHashes) npmDepsHash;

    installPhase = ''
      runHook preInstall
      cp -r dist $out
      runHook postInstall
    '';
  };

in rustPlatform.buildRustPackage {
  inherit pname version src;

  sourceRoot = "${src.name}/src-tauri";

  inherit (info.depHashes) cargoHash;

  postPatch = ''
    substituteInPlace tauri.conf.json \
      --replace-fail '"frontendDist": "../dist"' '"frontendDist": "${frontend}"'
    substituteInPlace .cargo/config.toml \
      --replace-fail '"-C", "link-arg=-fuse-ld=lld"' ""
  '';

  nativeBuildInputs = [ pkg-config makeWrapper ];

  buildInputs = [
    openssl
    glib
    gtk3
    dbus
    libsoup_3
    webkitgtk_4_1
    libayatana-appindicator
    sqlite # linked as -lsqlite3 (rusqlite/sqlx); no longer pulled in by webkitgtk
  ];

  doCheck = false;

  postFixup = ''
    wrapProgram $out/bin/kiro-account-manager \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath [ libayatana-appindicator ]}"
  '';

  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    mainProgram = "kiro-account-manager";
    platforms = lib.platforms.linux;
  };
}
