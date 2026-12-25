# VM test for nixosModules.pkg-mirror: the systemd units, their sandboxing, nginx, the TTL.
# Upstream is a directory of files addressed with file:// URLs and the package list is a
# local git repository, so the test needs no network.
#
#   nix build .#checks.x86_64-linux.pkg-mirror -L
{ pkgs, module }:

pkgs.testers.runNixOSTest {
  name = "pkg-mirror";

  nodes.machine = { pkgs, ... }: {
    imports = [ module ];
    services.pkg-mirror = {
      enable = true;
      repository.url = "file:///srv/repo";
      ttl = "30d";
      keep = 0;
      interval = "6h";
    };
    # the test script commits as root into a repository the service user owns
    programs.git = {
      enable = true;
      config.safe.directory = "*";
    };
    nix.settings.experimental-features = [ "nix-command" ];
    virtualisation.memorySize = 1024;
  };

  testScript = ''
    import json

    machine.wait_for_unit("multi-user.target")
    machine.wait_for_unit("nginx.service")
    machine.succeed("systemctl stop pkg-mirror-sync.timer")  # the test drives the syncs itself

    # ---- a fake upstream and a package list ------------------------------------------------
    machine.succeed("""
      mkdir -p /srv/up/a-1.0 /srv/up/a-2.0 /srv/repo/pkgs/a/a /srv/repo/pkgs/b/b
      echo one > /srv/up/a-1.0/hello.txt
      echo two > /srv/up/a-2.0/hello.txt
      tar -czf /srv/up/a-1.0.tar.gz -C /srv/up a-1.0
      tar -czf /srv/up/a-2.0.tar.gz -C /srv/up a-2.0
      echo flat > /srv/up/b-1.0.bin
      git init -q -b master /srv/repo
    """)

    def nar_hash(path):  # what Nix computes for an archive it unpacks (fetchzip / fetchFromGitHub)
        out = machine.succeed(f"nix store prefetch-file --json --unpack file://{path}")
        return json.loads(out)["hash"]

    def flat_hash(path):
        return machine.succeed(f"nix hash file --sri {path}").strip()

    def write_meta(path, meta):
        machine.succeed(f"cat > /srv/repo/pkgs/{path}/meta.json <<'EOF'\n{json.dumps(meta)}\nEOF")

    def commit(msg):
        machine.succeed(
            f"git -C /srv/repo add -A && git -C /srv/repo -c user.name=t -c user.email=t@t commit -qm '{msg}'"
            " && chown -R pkg-mirror:pkg-mirror /srv/repo"
        )

    def meta_a(version):
        return {"version": version, "sources": {"src": {
            "url": "file:///srv/up/a-{version}.tar.gz", "unpack": True,
            "hash": nar_hash(f"/srv/up/a-{version}.tar.gz")}}}

    def meta_b(hash):
        return {"version": "1.0", "sources": {"src": {"url": "file:///srv/up/b-{version}.bin", "hash": hash}}}

    def served(path):
        return machine.succeed(f"curl -s -o /dev/null -w '%{{http_code}}' http://localhost{path}").strip()

    def status():
        return json.loads(machine.succeed("curl -sf http://localhost/status.json"))

    write_meta("a/a", meta_a("1.0"))
    write_meta("b/b", meta_b(flat_hash("/srv/up/b-1.0.bin")))
    commit("initial")

    # ---- first sync: both sources are downloaded, verified and served -----------------------
    machine.succeed("systemctl start pkg-mirror-sync.service")
    machine.succeed("curl -sf http://localhost/srv/up/a-1.0.tar.gz | cmp - /srv/up/a-1.0.tar.gz")
    machine.succeed("curl -sf http://localhost/srv/up/b-1.0.bin | cmp - /srv/up/b-1.0.bin")
    s = status()
    assert s["ok"] and s["downloaded"] == 2 and s["failed"] == [], s

    # bookkeeping is never served; unknown paths are 404
    assert served("/.pkg-mirror/state.json") == "404"
    assert served("/nothing/here") == "404"

    # files belong to the service user and the unit is sandboxed
    machine.succeed("test $(stat -c %U /var/lib/pkg-mirror/files/srv/up/b-1.0.bin) = pkg-mirror")
    machine.succeed("systemctl show pkg-mirror-sync -p ProtectSystem | grep -qx ProtectSystem=strict")
    machine.succeed("systemctl cat pkg-mirror-sync.timer | grep -q 'OnUnitActiveSec=6h'")

    # ---- a version bump: the new file arrives, the old one stays until the TTL --------------
    write_meta("a/a", meta_a("2.0"))
    commit("a 2.0")
    machine.succeed("systemctl start pkg-mirror-sync.service")
    assert served("/srv/up/a-2.0.tar.gz") == "200"
    assert served("/srv/up/a-1.0.tar.gz") == "200", "outdated file must survive until the ttl"
    assert status()["outdated_kept"] == 1

    # ---- 40 days later the outdated file is gone, the current ones stay ---------------------
    machine.succeed("date -s '+40 days'")
    machine.succeed("systemctl start pkg-mirror-sync.service")
    assert served("/srv/up/a-1.0.tar.gz") == "404"
    assert served("/srv/up/a-2.0.tar.gz") == "200"
    assert served("/srv/up/b-1.0.bin") == "200"
    s = status()
    assert s["pruned"] == 1 and s["ok"], s

    # ---- upstream content that does not match meta.json: the unit fails, nothing is stored ----
    machine.succeed("echo changed > /srv/up/c-1.0.bin")
    write_meta("b/b", meta_b(flat_hash("/srv/up/b-1.0.bin")))  # unchanged
    machine.succeed("mkdir -p /srv/repo/pkgs/c/c")
    write_meta("c/c", {"version": "1.0", "sources": {"src": {
        "url": "file:///srv/up/c-{version}.bin", "hash": flat_hash("/srv/up/b-1.0.bin")}}})  # wrong hash
    commit("c with a wrong hash")
    machine.fail("systemctl start pkg-mirror-sync.service")
    s = status()
    assert not s["ok"] and s["failed"][0]["error"] == "hash mismatch", s
    assert served("/srv/up/c-1.0.bin") == "404"
    assert served("/srv/up/b-1.0.bin") == "200", "a failing source must not disturb the others"
  '';
}
