{ lib, appimageTools, fetchurl }:

let
  pname = "agent-orchestrator";
  version = "0.13.0";

  src = fetchurl {
    url = "https://github.com/Untrivial-ai/agent-orchestrator/releases/download/v${version}/agent-orchestrator-linux-x64.AppImage";
    hash = "sha256-MSyFKMFU0Y9aVHAd6mTK+YTerk1DEuttfhHguNXvpxI=";
  };
in appimageTools.wrapType2 {
  inherit pname version src;

  meta = {
    description = "Run and supervise teams of coding agents from planning to merge (AO desktop workspace)";
    homepage = "https://github.com/Untrivial-ai/agent-orchestrator";
    license = lib.licenses.asl20;
    mainProgram = "agent-orchestrator";
    platforms = [ "x86_64-linux" ];
  };
}
