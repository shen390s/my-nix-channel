# my-nix-channel

Personal Nix package channel: packages that are not in nixpkgs or need custom
patches. Exposed as a flat `packages.<system>` attrset (currently
`x86_64-linux` only).

## Usage

As a flake input:

```nix
{
  inputs.my-nix-channel.url = "path:/data/bigstore/projects/nix-pkgs/master";
  # then: my-nix-channel.packages.x86_64-linux.<name>
}
```

Directly:

```bash
nix build .#<name>      # build one package
nix shell .#<name>      # try it
nix flake check         # build everything
```

Some packages (e.g. `crush`) have unfree licenses; build them with
`NIXPKGS_ALLOW_UNFREE=1 nix build --impure .#<name>`.

## Packages

| Attr | Description |
|---|---|
| `agent-orchestrator` | Run and supervise teams of coding agents (AppImage) |
| `capnpc` | Cap'n Proto C compiler plugin |
| `cedro` | C preprocessor extensions |
| `claude-agent-acp` | ACP adapter for the Claude Agent SDK |
| `codegraph` | Code graph analysis tool |
| `craft-agents` | Agent-native AI assistant (AppImage) |
| `crush` | Agentic coding in the terminal |
| `deepseek-tui` | Agentic terminal frontend for open-weight coding models (CodeWhale) |
| `fj-ex` | Extensions for the Forgejo CLI |
| `gost-ctl` | Local gost control script |
| `hermes-agent` | Hermes agent, built from the upstream Nix expression |
| `kiro-account-manager` | Kiro IDE account manager |
| `kiro-cli` | Kiro CLI |
| `kiro-crew` | Kiro Crew workspace |
| `libcello_debug` | libcello, debug build |
| `llmfit` | Right-size LLM models to your hardware |
| `my-ttf-fonts` | Personal TrueType fonts |
| `open-knowledge` | AI-native markdown IDE and LLM wiki |
| `openwolf` | Context management middleware for AI coding assistants |
| `packcc` | PackCC parser generator (main branch) |
| `retex` | LuaLaTeX-compatible TeX engine written in Rust |
| `seadrive-fuse` | SeaDrive daemon with FUSE interface |
| `smolvm` | Run software with isolation by default |
| `solomd` | Local-first markdown editor |
| `struct2json` | Convert C structs to JSON |
| `texcraft` | Faster LaTeX editor (AppImage) |
| `tinylog` | Lightweight C logging library |
| `tla-toolbox` | IDE for the TLA+ tools |
| `uem` | Universal Emacs Manager |
| `unity_test_with_color` | Unity test framework with colored output |
| `xbuild` | Build helper |
| `zed` | High-performance code editor |
| `zlog_with_pkgconf` | zlog C logging library with pkg-config file |

## Updating packages

`tools/pkg-update` (Python 3, standard library only) checks upstream and upgrades packages:

```bash
tools/pkg-update --check                 # current vs latest for every known package
tools/pkg-update --check zed crush       # only these
tools/pkg-update --update                # upgrade every outdated package
tools/pkg-update --update llmfit         # upgrade one
tools/pkg-update --update llmfit --version 1.1.20   # pin a specific version
tools/pkg-update --trial hermes-agent    # dry run: changes, build, smoke test, then restore files
tools/pkg-update --list                  # known packages and their upstream source
```

`--trial` shows what changed upstream (commit list and compare link), applies the
upgrade, builds it, runs the binary with `--version`, reports PASS or FAIL and
puts the files back, so you can decide before running `--update`. It works for every
package, including `hermes-agent`, which is pinned to a commit (the "version" is the
new `main` commit).

`--update` rewrites `version`, recomputes the fetch hashes and
`cargoHash`/`npmDepsHash`/`vendorHash`, then runs `nix build .#<attr>`. If a step
fails, the package files are restored (`--keep-failed` keeps them). Other flags:
`--no-build`, `--nix-args "--builders ''"`, `--json` (with `--check`).
`GITHUB_TOKEN` raises the GitHub API rate limit. Package data is the single source
of truth in `pkgs/<x>/<name>/meta.json`: version, description, homepage, license,
source URLs and hashes (`{version}` is a placeholder), dependency hashes
(`cargoHash`, `npmDepsHash`) and an `update` object naming the upstream
(`{"src": ["github", "owner/repo"]}`; kinds and options are documented at the top of
the script). `package.nix` reads it with `builtins.fromJSON (builtins.readFile ./meta.json)`
and keeps only the build logic, so the tool edits JSON and never patches Nix.
The tool discovers packages by scanning `pkgs/`; a package without `meta.json` is
not tracked (`--list` shows them). Packages tracking a branch (`master`, `main`)
have none, and `hermes-agent` still uses the older `update.json` plus regex path.
New files must be `git add`ed, since flakes only see tracked files.

## Layout

```
flake.nix                                  inputs, wires default.nix into outputs
default.nix                                callPackage registry, flat export
pkgs/<first-letter>/<name>/package.nix     one package per directory
```

Patches and bundled assets live next to their `package.nix`.

## Adding a package

1. Create `pkgs/<first-letter>/<name>/package.nix`.
2. Add a `callPackage` line in the `let` block of `default.nix`, and export the attr in the final set.
3. `git add` the new files (flakes only see tracked files).
4. `nix build .#<name>`.

See `AGENTS.md` for packaging patterns and gotchas.
