{ lib, appimageTools, fetchurl }:

let
  pname = "texcraft";
  version = "0.38.0";

  src = fetchurl {
    url = "https://github.com/skadge/texcraft/releases/download/v${version}/TeXCraft-${version}-x86_64.AppImage";
    hash = "sha256-6yu4XyGufGs9Hk6uZwB6VGW8fzkpVW+t/dH0kEGMqyM=";
  };
in appimageTools.wrapType2 {
  inherit pname version src;

  meta = {
    description = "Faster LaTeX editor";
    homepage = "https://github.com/skadge/texcraft";
    license = lib.licenses.asl20;
    mainProgram = "texcraft";
    platforms = [ "x86_64-linux" ];
  };
}
