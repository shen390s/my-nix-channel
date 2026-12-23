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
