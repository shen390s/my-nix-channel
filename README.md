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
| `claude-code` | Claude Code CLI, re-exported from the flake input [sadjow/claude-code-nix](https://github.com/sadjow/claude-code-nix) (`nix flake update claude-code-nix` to update) |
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
| `pkg-mirror` | Hash-verified mirror of this channel's sources: sync, TTL cleanup (also `nixosModules.pkg-mirror`) |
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

## Download mirrors

Sources are fetched through mirror-aware wrappers (`lib/mirror.nix`) configured by
`mirrors.json`. A URL that starts with a rule's `from` is tried at each mirror
first and at the original URL last, so an unreachable mirror falls back to
upstream. This covers `fetchurl`, `fetchzip` and `fetchFromGitHub` in every
package. Downloads are checked against the hash in `meta.json`, so a mirror
can only affect availability, never the content.

```json
{
  "rewrites": [
    { "from": "https://github.com/", "to": ["https://mirror.example.org/github/"], "original": "last" }
  ],
  "hashedMirrors": ["https://cache.example.org"]
}
```

- `original`: `"last"` (default), `"first"` or `"never"`.
- `hashedMirrors`: hash-addressed mirrors (`<base>/sha256/<hex>`), added after the URLs.
- With the default empty `mirrors.json` every derivation is identical to a plain nixpkgs fetch.
- `tools/pkg-update` reads the same file: for every source it prefetches (and for the npm tarball
  behind a lockfile) it asks each mirror first and uses upstream last. It prints `mirror hit`,
  `mirror miss: <url>: not in the mirror (404)` or `mirror miss: ...: unreachable`, then
  `fetched from upstream`. A mirror gets at most 10 seconds to answer, so working off the LAN adds
  about 10 seconds per source rather than a hang. A new upstream version is always a miss until
  the mirror's next sync has fetched it, so `--update` normally downloads new versions from upstream.
- Not covered: crates.io and npm registry downloads made by `cargoHash` / `npmDepsHash` builds, and git fetches.

### Local mirror

`tools/pkg-mirror` builds a mirror directory from the sources in every `meta.json`
(default `/data/bigstore/pkg-mirror`, or `$PKG_MIRROR_DIR` / `--dir`). Files are stored
as `<dir>/<host>/<original URL path>`, and each one is checked against its hash before
it is stored.

```bash
tools/pkg-mirror --fill                 # download every missing source (or: --fill llmfit retex)
tools/pkg-mirror --status               # which sources are in the mirror
tools/pkg-mirror --prune                # dry run: list outdated files and the space they use
tools/pkg-mirror --prune --yes          # delete them, plus directories left empty
tools/pkg-mirror --prune --keep 1 --grace 14 --yes   # keep one rollback version per source, spare files < 14 days old
tools/pkg-mirror --rehash llmfit        # accept changed upstream content: rewrite the hash in meta.json
tools/pkg-mirror --serve --port 8080    # serve it on 127.0.0.1 (use nginx for the LAN)
tools/pkg-mirror --write-rules --url http://127.0.0.1:8080   # add one rule per host to mirrors.json
git add mirrors.json
```

### Upgrade server

`tools/pkg-upgrade` (module `services.pkg-upgrade`, `nixos/pkg-upgrade.nix`) finds newer upstream
versions, builds them on a builder host and publishes what worked, so `pkg-update` can read the
result instead of probing upstream. **It never commits or pushes to the repository.** With an Attic
token it also pushes each built output to a binary cache (see "Built outputs in Attic"); without one
it is a dry run (`"dry_run": true` in the report).

```bash
pkg-upgrade --run --git https://github.com/shen390s/my-nix-channel.git      # one cycle (or: ... retex llmfit)
pkg-upgrade --daemon --git <url> --interval 12h                             # the same on a loop
pkg-upgrade --status                                                        # the published report
```

A cycle (1) refreshes a scratch clone of the repository, (2) looks up the newest version of every
tracked package, (3) for each outdated package whose `meta.json` has `"auto": true` in its `update`
object (or that is named on the command line, or all of them with `--all`) bumps it in the scratch
clone, runs `nix build` and the smoke test, and (4) writes `upgrades.json` and, per built package,
`candidates/<pkg>/<version>/{patch.diff,meta.json,build.log}`. A package built or failed for the
same upstream version is not rebuilt (failures retry after `--retry-failed-after`, default 24h), and
an upstream lookup failure keeps an earlier built candidate. Packages that need manual steps
(`kiro-crew`, `open-knowledge`, `deepseek-tui`, `hermes-agent`, ...) stay un-marked and show as `manual`.

`pkg-update` uses the report. Put the server URL into `mirrors.json` (`"upgradeServer":
"http://172.16.1.27/_upgrades"`) or pass `--server`:

```bash
tools/pkg-update --check                  # versions and the server's verdict per package; no GitHub API calls
tools/pkg-update --check --upstream       # ignore the server and ask upstream
tools/pkg-update --apply llmfit           # apply the server's built candidate: git apply --index, hashes re-checked
tools/pkg-update --update                 # the same for every package the server built; the rest is computed here
git diff --cached && git commit           # reviewing and committing stays with you
```

**`--update` reuses the server's work.** For each outdated package the server has a `built` candidate
for, `--update` applies that candidate (the new version, source hashes, `cargoHash`/`npmDepsHash`,
lockfiles) instead of prefetching, resolving dependency hashes and building again: three packages take
about 2 seconds instead of minutes. It re-hashes the sources for this machine's system and does not repeat
the build, since the server built and smoke-tested it (`--build` builds it here too, `--verify-all` also
re-hashes the aarch64 and darwin sources, `--no-verify` skips the re-hash). Packages the server did not
build (`manual`, not yet built, an upstream that moved on since) are computed here exactly as before, and so
is a package whose patch no longer applies to your files. In a run without package names, packages the
server reports as `failed` or `pinned` are skipped; naming one tries it here. `--trial` prints the server's
verdict instead of trying again, and `--upstream` ignores the server altogether.

`--apply` refuses when your files differ from the repository revision the server built from, re-hashes
the sources before keeping the patch (`--no-verify` skips that), and `--build` builds it locally. With
the server unreachable (off the LAN) `--check` and `--update` say so once and ask upstream directly.

**Built outputs in Attic.** With `--attic-server https://attic.shenrs.eu --attic-cache nixos
--attic-token-file <file>` (module: `services.pkg-upgrade.attic.{server,cache,tokenFile}`), a built and
smoke-tested output is pushed with `attic push`, and the server checks that `<hash>.narinfo` is served.
The report then carries `candidate.cache = {url, public_key, store_path, pushed_at, verified}`. A missing or
empty token file means dry run; a push failure is recorded as `candidate.push_error` and never fails the
build. A candidate built earlier and never pushed is pushed on a later cycle if its store path still
exists. Only the first output of a multi-output package is pushed. Reading the cache needs no token.
`pkg-update --apply/--update` compares `nix eval .#<attr>.outPath` after applying with the pushed store
path: if equal, a build here is a download (`--build` adds the cache as substituter for that build); if
not (for example a local change to `package.nix`), it says the cache will not help. In `site_configs`
the incus1 bootstrap mints the push-only token (`atticd-atticadm make-token --push nixos`) into the
container, so no secret is handled by hand. Notes: Attic keeps paths for the cache's retention period
(14 days by default), and a LAN cache mirror in front of Attic (`localhost:8080`) may be asked first.

The report lives in `<mirror dir>/_upgrades/`, which the mirror's nginx serves and `pkg-mirror --prune`
never touches (like `.pkg-mirror/`, it is a reserved directory). The packages that build unattended
are the ones with `"auto": true` in their `update` entry; remove the flag to take one back to manual.

**Offloading the builds.** The cycle itself (lookups, bumping, prefetching, publishing) is light; only
`nix build` needs a real machine. An unprivileged container can run the cycle if every build is handed
to a remote builder: set `nix.settings.max-jobs = 0`, `nix.distributedBuilds = true` and a
`nix.buildMachines` entry for the builder. The container then only evaluates, and the built outputs are
copied back into its store for the smoke test (give it a weekly `nix.gc`, and `security.nesting` if the
smoke tests of bwrap-wrapped AppImages must run). In `site_configs` this is the `pkg-upgrade` LXC on
incus1 (`images/pkg-upgrade-lxc`), building on ollama through a restricted `pkg-builder` SSH key.

**Cycles on push.** `.github/workflows/pkg-upgrade.yml` runs on every push to master that touches
packages (and on manual dispatch) on a self-hosted runner labelled `pkg-upgrade`. In `site_configs` that
runner lives in the `pkg-upgrade` LXC: the job writes `/var/lib/pkg-upgrade-trigger/request`, and a
systemd path unit starts a cycle, after the one in progress if there is one. The runner cannot read the
build key or the Attic token. It is switched on by a fine-grained GitHub token in the SOPS file
`secrets/pkg-upgrade/runner_token` (see `images/pkg-upgrade-lxc`). Because the repository is public, set
"Require approval for all outside collaborators" under Settings > Actions > General, so fork pull
requests cannot run on the runner. The 12h timer stays, since new upstream releases need no push.

To run it directly on a NixOS builder instead:

```nix
{
  imports = [ inputs.my-nix.nixosModules.pkg-upgrade ];
  services.pkg-upgrade = {
    enable = true;
    repository.url = "https://github.com/shen390s/my-nix-channel.git";
    publishDir = "/data/bigstore/pkg-mirror/_upgrades";   # the mirror serves it at /_upgrades/
    manageDirectories = false;                            # the NFS directory already exists
  };
}
```

### Running the mirror as a service

The flake exports `nixosModules.pkg-mirror` (`nixos/pkg-mirror.nix`) and the package
`pkg-mirror`. With `services.pkg-mirror.enable = true` a systemd timer runs
`pkg-mirror --sync` and nginx serves the files over plain HTTP:

```nix
{
  imports = [ inputs.my-nix.nixosModules.pkg-mirror ];
  services.pkg-mirror = {
    enable = true;
    dataDir = "/data/bigstore/pkg-mirror";   # mirrored files
    repository.url = "https://github.com/shen390s/my-nix-channel.git";  # package list, fetched every run
    interval = "6h";  ttl = "30d";  keep = 1;
    proxy = "http://172.16.1.1:8118";        # github.com egress
  };
}
```

Each sync (1) fetches the repository and reads every `pkgs/*/*/meta.json`, (2) downloads
the sources that are missing, verified against their hashes, (3) asks upstream for the newest
release of every package and downloads that too (`trackLatest`, on by default), (4) deletes
files no package refers to any more once they have been outdated for `ttl`, except the `keep`
newest per source, and (5) writes `status.json`.

**Two versions per package stay live and are never pruned**: the one pinned in `meta.json`,
used for building, and the newest upstream release, so that `tools/pkg-update --trial` or
`--update` finds the new version in the mirror (a `mirror hit`) and validates it (hash, build,
smoke test) without waiting for the download. The pinned version has a recorded hash and is
verified against it. The newest has none yet, so it is checked to be a readable archive and
its hash is recorded in `state.json` (`latest_hashes`), the same trust model as the first
download in `pkg-update`. When you bump a package, the old pinned version becomes outdated and
follows the `ttl`. A failed lookup or download of the newest version (an API limit, an asset
that is not uploaded yet) never fails the sync; it appears in `status.json` as
`latest_errors` / `latest_failed`, and last run's newest files stay protected. Packages
pinned to a commit (`hermes-agent`) are not followed. Set `services.pkg-mirror.environmentFile`
to a file containing `GITHUB_TOKEN=...` if the GitHub API rate limit (60 requests per hour per
address) gets in the way. The TTL clock starts the first time a sync sees a file
outdated and restarts if it becomes current again; it is kept in `<stateDir>/state.json`, so
keep `stateDir` on local disk and carry it over when the machine is rebuilt. Without
`repository.url` the package list is the snapshot baked into the package, which changes only
when the package is rebuilt.

```bash
systemctl start pkg-mirror-sync        # sync now (non-zero exit when a source failed)
systemctl list-timers pkg-mirror-sync
curl http://<host>/status.json         # last run: ok, downloaded, failed[], pruned, revision,
                                       # latest_pending (newer upstream versions), latest_downloaded, latest_failed
tools/pkg-mirror --fill --latest       # the same two-version fill by hand (also --status / --prune --latest)
journalctl -u pkg-mirror-sync
sudo -u pkg-mirror pkg-mirror --dir <dataDir> --state-dir <stateDir> --status   # manual runs as the service user
```

A failed source (an upstream hash change, a download error) fails the unit and is listed in
`status.json`; the other sources and the prune still run. `pkg-mirror --daemon --interval 6h`
does the same loop without systemd, e.g. in an OCI container. The VM test
`nix build .#checks.x86_64-linux.pkg-mirror -L` exercises the units, nginx, the TTL and the
failure case with a local git repository and `file://` sources (needs KVM).

If `--fill` reports a hash mismatch, upstream no longer serves the content that
`meta.json` records (a moved branch or a re-published release asset). It prints both
hashes. Look at what changed first, since a changed hash can also mean a tampered
download. Then either pin the package to the commit or release that matches the old
hash, or run `--rehash <package>` to accept the new content. `--rehash` needs explicit
package names, updates `meta.json`, stores the file in the mirror and leaves the change
staged for review. Packages that track a branch (`rev: "main"`) drift on every upstream
push, so pin them to a commit (`"rev": "<sha>"`) for reproducible builds.

Run `--fill` again after `tools/pkg-update --update` to pick up new versions, and
`--prune --yes` to drop old ones. A file is outdated when no package's `meta.json`
refers to its URL any more (sources of all systems count, so files filled with
`--all-systems` are never pruned by mistake). `--prune` is a dry run unless you pass
`--yes`; `--keep N` retains the N newest outdated versions per source for rollbacks
(versions are grouped by file name with the digits ignored); `--grace DAYS` spares
files modified in the last DAYS days. Only regular files inside the mirror directory
are touched; symlinks and the directory itself are left alone. Only the current system's sources are fetched
(`--all-systems` adds aarch64 and darwin). To serve the directory to other machines,
point nginx at it (`root <dir>;`) and use that URL for `--url`. As an alternative to
filling it up front, nginx can fill it on demand with `proxy_pass` plus `proxy_store`
for each host.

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
