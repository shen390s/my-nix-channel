{
  lib,
  python312Packages,
  fetchFromGitHub,
  nodejs_22,
  makeWrapper,
  uv,
}:

let
  info = builtins.fromJSON (builtins.readFile ./meta.json);
  s = info.sources.src;
  at = lib.replaceStrings [ "{version}" ] [ info.version ];
  python = python312Packages;

  # pdfplumber's test suite pulls in scipy/jupyter-server which have flaky tests.
  # Override pdfplumber to skip its check phase to avoid those transitive test failures.
  pdfplumber = python.pdfplumber.overridePythonAttrs (old: {
    doCheck = false;
    doInstallCheck = false;
  });

  # Pre-built dashboard SPA (built from website/ with `npm ci && npm run build`).
  # To rebuild: cd into a KiroCrew v0.17.0 checkout, cd website,
  # npm ci && npm run build
  # then tar the resulting website/dist (rooted at ./) into
  # pkgs/k/kiro-crew/dashboard.tar.gz.
  dashboard = builtins.path {
    name = "kirocrew-dashboard-${info.version}";
    path = ./dashboard.tar.gz;
  };
in python.buildPythonApplication rec {
  pname = "kirocrew";
  inherit (info) version;
  pyproject = true;

  src = fetchFromGitHub {
    inherit (s) owner repo hash;
    rev = at s.rev;
  };

  build-system = [
    python.setuptools
    python.wheel
  ];

  dependencies = [
    python.aiohttp
    python.yarl
    python.websockets
    python.cron-descriptor
    python.croniter
    python.pathspec
    python.numpy
    python.snowballstemmer
    python.jinja2
    python.typing-extensions
    python.openpyxl
    python.python-docx
    pdfplumber
    python.defusedxml
    python.qrcode
    python.cryptography
    python.requests
    python.pyyaml
    python.opentelemetry-api
    python.opentelemetry-sdk
    python.slack-sdk
    python.httpx
    python.h2
    python.multidict
    python.jsonschema
    python.markdown-it-py
    python.tzdata
    python.olefile
    python.publicsuffixlist
    python.tqdm
    python.opentelemetry-exporter-otlp-proto-http
  ];

  nativeBuildInputs = [
    makeWrapper
    python.pythonRelaxDepsHook
  ];

  # Relax version pins that are too strict for nixpkgs-unstable
  pythonRelaxDeps = [
    "websockets"
    "cron-descriptor"
    "croniter"
    "cryptography"
    "publicsuffixlist"
    "opentelemetry-exporter-otlp-proto-http"
  ];

  # pysqlite3-binary is a binary wheel not available in nixpkgs;
  # Python 3.12 ships sqlite3 in its stdlib which is sufficient.
  pythonRemoveDeps = [
    "pysqlite3-binary"
    # rjieba (Chinese query splitting) is not in nixpkgs; search falls back
    # to per-character splitting without it.
    "rjieba"
    "uv"
    # mcp (pinned ==2.3.0) is only used by the optional Slack v2 / bot messaging
    # channel servers (Feature Previews); kiro_crew itself never imports it.
    "mcp"
  ];

  # Skip tests — they require network and dev tooling
  doCheck = false;

  # Raise the ACP request timeout (30s -> 90s).
  patches = [
    ./increase-timeouts.patch
  ];

  # Stage the pre-built dashboard into the source tree so setup.py's
  # BuildWithFrontend class picks it up and includes it in the wheel.
  preBuild = ''
    mkdir -p src/kiro_crew/static/dist
    tar xzf ${dashboard} -C src/kiro_crew/static/dist/
  '';

  postInstall = ''
    wrapProgram $out/bin/kirocrew \
      --prefix PATH : ${lib.makeBinPath [ nodejs_22 uv ]}
  '';

  meta = {
    inherit (info) description homepage;
    license = lib.licenses.${info.license};
    mainProgram = "kirocrew";
    platforms = lib.platforms.unix;
  };
}
