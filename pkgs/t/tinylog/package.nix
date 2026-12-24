{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  with_pkgconf? false,
}:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  s = info.sources.src;
  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
#    maintainers = with lib.maintainers; [ matthiasbeyer ];
#    mainProgram = "zlog-chk-conf";
    platforms = lib.platforms.unix;
  };
  pname = "tlog";
  inherit (info) version;
in
stdenv.mkDerivation (finalAttrs: {
  pname = pname;
  version = version;
                 
  src = fetchFromGitHub {
    inherit (s) owner repo rev hash;
  };

  nativeBuildInputs = [ cmake ];

  postInstall = ''
    mkdir -p $out/lib/pkgconfig
    cat >$out/lib/pkgconfig/tinylog.pc <<EOF
    prefix=$out
    exec_prefix=\''${prefix}
    libdir=$out/lib
    includedir=\''${prefix}/include

    Name: ${pname}
    Description: ${meta.description}
    Version: ${version}
    Libs: -L\''${libdir} -ltlog
    Cflags: -I\''${includedir}
    EOF
  '';
  
  inherit meta;
})
