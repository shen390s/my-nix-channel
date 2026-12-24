{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
}:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  s = info.sources.src;
  at = lib.replaceStrings [ "{version}" ] [ info.version ];
  pname = "unity-test";
  inherit (info) version;
  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    maintainers = [ lib.maintainers.i01011001 ];
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = pname;
  version = version;
  
  src = fetchFromGitHub {
    inherit (s) owner repo hash;
    tag = at s.tag;
  };

  nativeBuildInputs = [ cmake ];
  # makeFlags = [ "UNITY_OUTPUT_COLOR=1" ];
  env.NIX_CFLAGS_COMPILE = "-DUNITY_OUTPUT_COLOR=1";
  doCheck = true;

  postInstall = ''
    mkdir -p $out/lib/pkgconfig
    cat >$out/lib/pkgconfig/unity.pc <<EOF
    prefix=$out
    exec_prefix=\''${prefix}
    libdir=$out/lib
    includedir=\''${prefix}/include

    Name: ${pname}
    Description: ${meta.description}
    Version: ${version}
    Libs: -L\''${libdir} -lunity
    Cflags: -I\''${includedir}
    EOF
  '';
  

})
