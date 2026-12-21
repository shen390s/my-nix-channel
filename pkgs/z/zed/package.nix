{ lib
, stdenv
, fetchurl
, autoPatchelfHook
, makeWrapper
, glibc
, fontconfig
, freetype
, openssl
, glib
, alsa-lib
, libxkbcommon
, wayland
, libxcb
, libGL
, vulkan-loader
, libx11
, libxext
, zlib
, curl
, nodejs
}:

let
  pname = "zed";
  version = "1.33.0";

  srcs = {
    x86_64-linux = fetchurl {
      url = "https://github.com/zed-industries/zed/releases/download/v${version}/zed-linux-x86_64.tar.gz";
      hash = "sha256-b68UWNa3cxW5240eXSzo04vwsO0xtw1UarwEB2DaPro=";
    };
    aarch64-linux = fetchurl {
      url = "https://github.com/zed-industries/zed/releases/download/v${version}/zed-linux-aarch64.tar.gz";
      hash = "sha256-xQcFid+SLNrRLyR9LaZiKaebr2SJYRcfz2vU5bRjFY8=";
    };
  };

  # Libraries the editor dlopen's at runtime (GPU / Wayland). These are not
  # recorded as DT_NEEDED, so autoPatchelfHook won't add them automatically;
  # they are appended to the editor's RUNPATH explicitly below.
  runtimeLibs = [
    libGL
    vulkan-loader
    wayland
    libxkbcommon
    libx11
    libxcb
  ];
in
stdenv.mkDerivation {
  inherit pname version;

  src = srcs.${stdenv.hostPlatform.system} or (throw "Unsupported system: ${stdenv.hostPlatform.system}");

  sourceRoot = ".";

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = [
    glibc
    stdenv.cc.cc.lib
    fontconfig
    freetype
    openssl
    glib
    alsa-lib
    libxkbcommon
    wayland
    libxcb
    libGL
    vulkan-loader
    libx11
    libxext
    zlib
    curl
  ];

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  # Append the runtime GPU/Wayland libs (dlopen'd, not DT_NEEDED) to every
  # patched ELF so the renderer can start.
  appendRunpaths = lib.makeSearchPath "lib" runtimeLibs;

  installPhase = ''
    runHook preInstall

    # Tarball layout: zed.app/{bin/zed (cli), libexec/zed-editor, lib, share}
    # The cli resolves the editor via "../libexec/zed-editor" relative to its
    # own physical location, so mirror that layout: cli in $out/bin, editor in
    # $out/libexec.
    install -Dm755 zed.app/libexec/zed-editor $out/libexec/zed-editor
    install -Dm755 zed.app/bin/zed $out/bin/zed

    # Desktop entry + icons
    cp -r zed.app/share $out/share

    # Disable in-place auto-updates (managed by Nix), and let the editor spawn
    # node for extensions/language servers.
    wrapProgram $out/libexec/zed-editor \
      --set-default ZED_UPDATE_EXPLANATION "Zed was installed via Nix; auto-updates are disabled." \
      --suffix PATH : ${lib.makeBinPath [ nodejs ]}

    runHook postInstall
  '';

  meta = {
    description = "High-performance, multiplayer code editor from the creators of Atom and Tree-sitter";
    homepage = "https://github.com/zed-industries/zed";
    license = lib.licenses.gpl3Plus;
    mainProgram = "zed";
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
