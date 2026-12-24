{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  pkgs,
}:

let
  pname = "uem";
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  s = info.sources.src;
  inherit (info) version;
  meta = {
    inherit (info) description homepage;
    license = lib.licenses.bsd3;
    maintainers = [ lib.maintainers.i01011001 ];
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = pname;
  version = version;
  
  src = fetchFromGitHub {
    inherit (s) owner repo rev hash;
  };

  buildInputs = with pkgs; [ 
    roswell 
    patchelf
    sbcl
    zstd
  ];

  propagatedBuildInputs = with pkgs; [
    zstd
  ];

  __noChroot = true;
  doCheck = true; 
  dontStrip = true;

  configurePhase = ''
    export ROSWELL_HOME=$PWD/.roswell
    export HOME=$TMP
    ros setup
    ros use sbcl-bin/system
  '';
  
  buildPhase = ''
     set -e
     cat >$ROSWELL_HOME/init.lisp <<EOF
       (ros:ensure-asdf)
       (push (uiop:ensure-directory-pathname "$src/") asdf:*central-registry*)
     EOF
     cp -Rf $src/roswell .
     ros build  roswell/uem.ros 
  '';          

  installPhase = ''
     mkdir -p $out/bin
     cp roswell/uem $out/bin
     cp -Rf $src/modules $out
  '';
})
