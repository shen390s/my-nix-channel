{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  openssl,
}:

rustPlatform.buildRustPackage {
  pname = "fj-ex";
  version = "0.1.12";

  src = fetchFromGitHub {
    owner = "JKamsker";
    repo = "forgejo-cli-ex";
    rev = "v0.1.12";
    hash = "sha256-SWKh6fXjRrNdwvwkmGE+cwb99SdxlwDwhXJGEajCtIQ=";
  };

  cargoHash = "sha256-ocJc9zExMJnXBt2ixQoLy6W0h2KsHvZG50B0vzbx+kE=";

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ openssl ];

  doCheck = false;

  meta = {
    description = "Extends the Forgejo CLI (fj) with features that need web UI endpoints";
    homepage = "https://github.com/JKamsker/forgejo-cli-ex";
    license = lib.licenses.lgpl3Plus;
    mainProgram = "fj-ex";
    platforms = lib.platforms.linux;
  };
}
