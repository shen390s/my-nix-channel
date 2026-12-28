# AGENTS.md

Personal Nix package channel, consumed as a flake input by the owner's NixOS
infrastructure. It packages binaries and apps that are not in nixpkgs (or that
need custom patches) and exposes them as a **flat** `packages.<system>` attrset.

Extra project docs live in `.kiro/steering/` (`product.md`, `structure.md`,
`tech.md`) — read them for background; this file focuses on non-obvious facts
an agent will otherwise discover the hard way.

## Commands

```bash
nix build .#<name>     # build one package (name = attr in default.nix)
nix flake check        # build ALL packages / catch breakage
nix develop            # enter dev shell (mirrors uem's nativeBuildInputs)
nix shell .#<name>     # run a package interactively
```

There is no CI, Makefile, or test runner. `nix build`/`nix flake check` are the
only verification.

## Architecture

```
flake.nix     inputs + wires default.nix into flake outputs (packages)
default.nix   central registry: callPackage every package.nix, export flat attrset
pkgs/<first-letter>/<name>/package.nix   self-contained package def + co-located assets
```

- **`flake.nix`** declares inputs (nixpkgs `nixos-unstable`, flake-utils,
  pyproject-nix, uv2nix, pyproject-build-systems, npm-lockfile-fix) and passes
  them into `default.nix`.
- **`default.nix`** is the single source of truth: every package is `callPackage`d
  in a `let` block and re-exported in the final attrset. It also holds
  `overrideAttrs` customizations of upstream packages (e.g. `packcc`,
  `libcello_debug`, `unity_test_with_color`).
- **Package dirs** are `pkgs/<first-letter>/<name>/`, one package per directory,
  always named `package.nix` (never `default.nix`). Patches (`.patch`) and
  bundled assets (`package-lock.json`) live next to it.

## Adding a package

1. Create `pkgs/<first-letter>/<name>/package.nix`.
2. Add a `callPackage ./pkgs/<first-letter>/<name>/package.nix {}` line in the
   `default.nix` `let` block (pass only the inputs the package needs).
3. Export the attr in the final `{ ... }` attrset at the bottom of `default.nix`.
4. **`git add` the new files** — flake evaluation is git-aware, so untracked
   files are invisible to `nix build`.
5. `nix build .#<name>` to verify.

## Common packaging patterns

- **Pre-built binary** (most common): a `srcs = { x86_64-linux = ...; aarch64-linux = ...; }`
  attrset of `fetchurl`s, then `src = srcs.${stdenv.hostPlatform.system} or (throw ...)`.
  Uses `sourceRoot = "."`, `dontConfigure = true`, `dontBuild = true`,
  `autoPatchelfHook` with `glibc stdenv.cc.cc.lib` (plus `zlib`/`xorg.*` as
  needed), `dontStrip = true`, and
  `sourceProvenance = [ lib.sourceTypes.binaryNativeCode ]`. See
  `pkgs/k/kiro-cli/package.nix`, `pkgs/c/crush/package.nix`.
- **AppImage**: `appimageTools.wrapType2 { inherit pname version src; }`
  (`pkgs/c/craft-agents/package.nix`).
- **Python**: `python.buildPythonApplication { pyproject = true; ... }` with
  `pythonRelaxDepsHook`/`pythonRelaxDeps`/`pythonRemoveDeps` for pin conflicts
  and co-located patches (`pkgs/k/kiro-crew/package.nix`).
- **.deb**: `dpkg-deb -x $src .` in `unpackPhase`, then `makeWrapper` +
  `LD_LIBRARY_PATH` (`pkgs/s/solomd/package.nix`).
- **Rust**: `rustPlatform.buildRustPackage` (`pkgs/l/llmfit`, `pkgs/d/deepseek-tui`).
- **Node**: `buildNpmPackage` with `npmDepsHash`, `dontNpmInstall = true`, manual
  `installPhase` copying `dist`/`node_modules` and wrapping
  (`pkgs/c/claude-agent-acp/package.nix`, `pkgs/o/openwolf/package.nix`).
- **C library**: `cmake` build + a hand-written `pkg-config` `.pc` file in
  `postInstall` (see `pkgs/u/unity-test`, `pkgs/z/zlog`, `pkgs/t/tinylog`).
- **Tauri/Rust+frontend**: build the JS frontend with a nested `buildNpmPackage`,
  then point `frontendDist` at it via `substituteInPlace tauri.conf.json`
  (`pkgs/k/kiro-account-manager/package.nix`).

## Gotchas

- **`result` symlinks are not gitignored.** `.gitignore` contains only `*~`, so
  every `nix build` leaves `result` / `result-N` untracked symlinks that pollute
  `git status`. Don't commit them; don't "clean them up" into a commit.
- **`git add` before building.** New package files, patches, and
  `package-lock.json` files are invisible to `nix build` until tracked.
- **`flake.nix` only builds `x86_64-linux`.** Many `package.nix` files declare
  `aarch64-linux` in `srcs`/`platforms`, but `supportedSystems = [ "x86_64-linux" ]`
  means the flake cannot build those until aarch64-linux is added there.
- **`cargoHash = lib.fakeHash`** in `pkgs/d/deepseek-tui/package.nix` is
  deliberately unpinned. `nix build` will print the correct hash; replace the
  placeholder with it (don't ship `lib.fakeHash` in a new package).
- **Two hash field names coexist.** Older files use `sha256 = "..."`, newer use
  `hash = "sha256-..."` (SRI). Both are valid — don't rewrite one style to the
  other. Some files keep commented-out old hashes above the current one.
- **Directory name ≠ `pname` ≠ attr name.** `pkgs/d/deepseek-tui/` builds
  `pname = "codewhale"`; `pkgs/t/tinylog/` builds `pname = "tlog"`;
  `pkgs/g/gost-ctl/` is a local shell script built with `src = ./.;` (not a
  fetched release). In `default.nix` the exported attr can also differ:
  `my-ttf-fonts`, `zlog_with_pkgconf`, `unity_test_with_color`, `libcello_debug`,
  `packcc` (exported from `packcc_main`). The `nix build .#<name>` target is the
  **attr name**, not `pname`.
- **`hermes-agent` is unusual.** `pkgs/h/hermes-agent/package.nix` delegates to
  the upstream repo's own `nix/hermes-agent.nix` via
  `callPackage "${src}/nix/hermes-agent.nix"`, and defines a local `tirith`
  stub to stop a runtime self-download. It needs `uv2nix`, `pyproject-nix`,
  `pyproject-build-systems`, and `npm-lockfile-fix` threaded through from
  `flake.nix` → `default.nix`.
- **pkg-config heredocs need `\''${prefix}`** to produce a literal `${prefix}`
  in the generated `.pc` file (see the C-library pattern above).
- **`nixos-unstable` follows upstream.** Bumping a version means updating
  `version` and the corresponding `hash`/`sha256` in lockstep; a moved
  upstream tag/rev invalidates the hash (see commit "fix: update c-capnproto
  sha256 hash (main branch moved)").
- **`__noChroot = true`** appears in `pkgs/u/uem/package.nix` because Roswell/SBCL
  needs network and a writable `$HOME` during the build — don't remove it casually.
- **kiro-crew's dashboard is built from source** (`buildNpmPackage` over the
  release's `website/`, exposed as `.#kiro-crew.dashboard`), not committed as a
  tarball. Its `npmDepsHash` is in `meta.json` `depHashes`, so `pkg-update`
  recomputes it on a version bump.

## Style

- Two-argument indentation; `{ lib, stdenv, ... }` inputs, often with a trailing
  `,` and `...` for tolerance to extra args.
- `meta` always set (description, homepage, license, `mainProgram`,
  `platforms`); `mainProgram` names the binary invoked by `nix run`.
- `doCheck = false` for most pre-built/upstream packages (upstream tests are
  not relevant to packaging). Exceptions: `pkgs/u/unity-test` and `pkgs/u/uem`
  keep `doCheck = true`.
- Prefer `hash =` (SRI) for new packages.
