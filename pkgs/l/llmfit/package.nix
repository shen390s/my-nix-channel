{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  openssl,
}:

rustPlatform.buildRustPackage {
  pname = "llmfit";
  version = "1.1.26";

  src = fetchFromGitHub {
    owner = "AlexsJones";
    repo = "llmfit";
    rev = "v1.1.26";
    hash = "sha256-KCoqr3N912EFLCQ5b4U79M30Qx1InW3cdG4u2cXBmT4=";
  };

  cargoHash = "sha256-a3K78oCiPApVwLpybqN9nq5s2o7ywMAGWP6XtGChk5M=";

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ openssl ];

  doCheck = false;

  meta = {
    description = "Right-size LLM models to your system hardware. Interactive TUI and CLI.";
    homepage = "https://github.com/AlexsJones/llmfit";
    license = lib.licenses.mit;
    mainProgram = "llmfit";
  };
}
