{ lib, stdenv, buildNpmPackage, fetchurl, makeWrapper, autoPatchelfHook, nodejs_24, cacert }:

buildNpmPackage rec {
  pname = "open-knowledge";
  version = "0.89.23";

  # Prebuilt npm package: dist/ is already bundled (tsdown), and dist/native/
  # ships prebuilt NAPI .node binaries for every platform. We only need to
  # populate the production node_modules for the few runtime deps that are not
  # inlined by the bundler (yjs, @napi-rs/keyring, ajv, ...).
  src = fetchurl {
    url = "https://registry.npmjs.org/@inkeep/open-knowledge/-/open-knowledge-${version}.tgz";
    hash = "sha256-7JW3ILDxU0PXRPwqeOPsgWuxSO1q2OyTPeymb2554MU=";
  };

  sourceRoot = ".";
  unpackPhase = ''
    mkdir -p $sourceRoot
    tar xzf $src --strip-components=1 -C $sourceRoot
  '';

  # The published package.json references unpublished workspace devDependencies
  # (@inkeep/open-knowledge-{app,core,server,native-config}) that npm cannot
  # resolve. Swap in a trimmed manifest + matching lockfile with only the
  # production deps.
  postPatch = ''
    cp ${./package.json} package.json
    cp ${./package-lock.json} package-lock.json
  '';

  npmDepsHash = "sha256-CRp0Q3xfMqiofFRiFmb7Y+4RObrOjBxDXoW9BA5g+WM=";

  nodejs = nodejs_24;

  # dist/ is already built upstream; there is no build step to run.
  dontNpmBuild = true;

  nativeBuildInputs = [ makeWrapper ] ++ lib.optional stdenv.isLinux autoPatchelfHook;
  buildInputs = lib.optionals stdenv.isLinux [ stdenv.cc.cc.lib ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib/open-knowledge
    cp -r dist package.json node_modules $out/lib/open-knowledge/

    makeWrapper ${nodejs}/bin/node $out/bin/ok \
      --add-flags "$out/lib/open-knowledge/dist/cli.mjs" \
      --set-default SSL_CERT_FILE "${cacert}/etc/ssl/certs/ca-bundle.crt" \
      --set-default SSL_CERT_DIR "${cacert}/etc/ssl/certs"
    ln -s $out/bin/ok $out/bin/open-knowledge

    runHook postInstall
  '';

  # Only the native binaries for the current platform need patching; the rest
  # are for other systems and are never loaded here.
  autoPatchelfIgnoreMissingDeps = true;

  meta = {
    description = "Beautiful, AI-native markdown IDE and LLM wiki (ok CLI + local web editor)";
    homepage = "https://github.com/inkeep/open-knowledge";
    license = lib.licenses.gpl3Plus;
    mainProgram = "ok";
    platforms = lib.platforms.linux;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
