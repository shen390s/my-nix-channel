{ lib, appimageTools, fetchurl }:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  inherit (info) version;
  pname = "texcraft";

  src = fetchurl {
    url = lib.replaceStrings [ "{version}" ] [ version ] info.sources.src.url;
    inherit (info.sources.src) hash;
  };
in appimageTools.wrapType2 {
  inherit pname version src;

  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    mainProgram = "texcraft";
    platforms = [ "x86_64-linux" ];
  };
}
