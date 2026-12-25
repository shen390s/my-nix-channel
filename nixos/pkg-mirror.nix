# NixOS module: keep a local mirror of this channel's package sources up to date and serve it.
#
#   services.pkg-mirror = {
#     enable = true;
#     dataDir = "/data/bigstore/pkg-mirror";                 # the mirrored files
#     repository.url = "https://example.org/my-nix-channel.git";  # optional, see below
#     ttl = "30d";  keep = 1;  interval = "6h";
#   };
#
# A systemd timer runs `pkg-mirror --sync` every `interval`: it refreshes the package list
# (a shallow clone of `repository.url`, or the snapshot baked into the package when the url is
# null), downloads missing sources (hash-verified), and deletes files that no package refers to
# any more once they have been outdated for `ttl` (keeping the `keep` newest per source).
# nginx serves `dataDir` over plain HTTP; /status.json reports the last run.
#
# Point clients at it with mirrors.json (`pkg-mirror --write-rules --url http://<host>`).
{ config, lib, pkgs, ... }:

let
  inherit (lib) mkEnableOption mkIf mkOption types;
  cfg = config.services.pkg-mirror;

  syncArgs =
    [ "--sync" "--dir" cfg.dataDir "--state-dir" cfg.stateDir "--ttl" cfg.ttl "--keep" (toString cfg.keep) ]
    ++ lib.optionals (cfg.repository.url != null) [ "--git" cfg.repository.url "--branch" cfg.repository.branch ]
    ++ lib.optional (!cfg.trackLatest) "--no-latest"
    ++ lib.optional cfg.allSystems "--all-systems"
    ++ lib.optionals (cfg.rateLimit != null) [ "--rate" cfg.rateLimit ]
    ++ cfg.extraArgs;

  proxyEnv = lib.optionalAttrs (cfg.proxy != null) {
    http_proxy = cfg.proxy;
    https_proxy = cfg.proxy;
    HTTP_PROXY = cfg.proxy;
    HTTPS_PROXY = cfg.proxy;
    no_proxy = cfg.noProxy;
    NO_PROXY = cfg.noProxy;
  };
in
{
  options.services.pkg-mirror = {
    enable = mkEnableOption "the package source mirror (sync timer + HTTP server)";

    package = mkOption {
      type = types.package;
      description = "The pkg-mirror package (set by the flake's nixosModules.pkg-mirror).";
    };

    dataDir = mkOption {
      type = types.path;
      default = "/var/lib/pkg-mirror/files";
      description = "Where the mirrored files live: <dataDir>/<host>/<original URL path>.";
    };

    stateDir = mkOption {
      type = types.path;
      default = "/var/lib/pkg-mirror/state";
      description = "Bookkeeping: state.json (TTL clocks), status.json, the repository clone, the lock. Keep it on local disk.";
    };

    manageDataDir = mkOption {
      type = types.bool;
      default = true;
      description = ''
        Create dataDir owned by the service user. Turn it off when dataDir is a bind mount or NFS
        export prepared elsewhere (an in-container chown fails there); stateDir is always created.
      '';
    };

    user = mkOption { type = types.str; default = "pkg-mirror"; description = "User the sync runs as."; };
    group = mkOption { type = types.str; default = "pkg-mirror"; description = "Group the sync runs as."; };

    repository = {
      url = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "https://github.com/shen390s/my-nix-channel.git";
        description = ''
          Git repository to read pkgs/*/*/meta.json from; the sync fetches it every run, so a pushed
          version bump is mirrored without rebuilding anything. null uses the snapshot baked into
          the package, which only changes when the package is rebuilt.
        '';
      };
      branch = mkOption { type = types.str; default = "master"; description = "Branch to follow."; };
    };

    interval = mkOption {
      type = types.str;
      default = "6h";
      description = "Time between syncs (systemd time span, first run 2 minutes after boot).";
    };

    ttl = mkOption {
      type = types.str;
      default = "30d";
      description = "How long a file stays after it became outdated (pkg-mirror duration: 30d, 12h, 45m; 0 = delete at once).";
    };

    keep = mkOption {
      type = types.ints.unsigned;
      default = 1;
      description = "Always keep this many of the newest outdated files per source (rollback copies), even past the ttl.";
    };

    trackLatest = mkOption {
      type = types.bool;
      default = true;
      description = ''
        Besides the version pinned in each meta.json (for building), also mirror the newest upstream
        release of every package, so `pkg-update --trial/--update` finds the new version in the mirror
        and validates it quickly. Both versions are never pruned. The newest version has no recorded
        hash yet: it is downloaded from upstream, checked to be a readable archive, and its hash is
        written to state.json. A failed lookup or download never fails the sync.
      '';
    };

    environmentFile = mkOption {
      type = types.nullOr types.path;
      default = null;
      example = "/run/secrets/pkg-mirror.env";
      description = ''
        File with extra environment variables for the sync, e.g. `GITHUB_TOKEN=...`. Looking up the
        newest versions makes one GitHub API call per package every sync, which can exceed the 60
        requests per hour that unauthenticated clients behind one address get; a token lifts that.
      '';
    };

    allSystems = mkOption {
      type = types.bool;
      default = false;
      description = "Also mirror the aarch64 and darwin sources (only x86_64-linux otherwise).";
    };

    rateLimit = mkOption {
      type = types.nullOr types.str;
      default = null;
      example = "10m";
      description = "Download bandwidth limit per transfer (curl --limit-rate syntax).";
    };

    proxy = mkOption {
      type = types.nullOr types.str;
      default = null;
      example = "http://172.16.1.1:8118";
      description = "HTTP proxy for downloads and git (the sources are mostly on github.com).";
    };

    noProxy = mkOption {
      type = types.str;
      default = "localhost,127.0.0.1";
      description = "Hosts that bypass the proxy.";
    };

    extraArgs = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "Extra arguments for `pkg-mirror --sync`.";
    };

    nginx = {
      enable = mkOption { type = types.bool; default = true; description = "Serve dataDir with nginx (plain HTTP)."; };
      listenAddresses = mkOption {
        type = types.listOf types.str;
        default = [ "0.0.0.0" ];
        description = "Addresses nginx listens on.";
      };
      port = mkOption { type = types.port; default = 80; description = "TCP port."; };
    };

    openFirewall = mkOption {
      type = types.bool;
      default = false;
      description = "Open the nginx port in the firewall.";
    };
  };

  config = mkIf cfg.enable {
    users.users.${cfg.user} = {
      isSystemUser = true;
      group = cfg.group;
      home = cfg.stateDir;
    };
    users.groups.${cfg.group} = { };

    # `pkg-mirror` on the PATH for manual runs: use `sudo -u ${cfg.user} pkg-mirror --dir ${cfg.dataDir} ...`
    # so files and state keep the right owner.
    environment.systemPackages = [ cfg.package ];

    systemd.tmpfiles.rules =
      [ "d ${cfg.stateDir} 0755 ${cfg.user} ${cfg.group} -" ]
      ++ lib.optional cfg.manageDataDir "d ${cfg.dataDir} 0755 ${cfg.user} ${cfg.group} -";

    systemd.services.pkg-mirror-sync = {
      description = "Sync the package source mirror (fill, then prune outdated files)";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      environment = proxyEnv // {
        HOME = cfg.stateDir;
        XDG_CACHE_HOME = "${cfg.stateDir}/cache";
      };
      serviceConfig = lib.optionalAttrs (cfg.environmentFile != null) {
        EnvironmentFile = cfg.environmentFile;
      } // {
        Type = "oneshot";
        User = cfg.user;
        Group = cfg.group;
        UMask = "0022";
        ExecStart = "${cfg.package}/bin/pkg-mirror ${lib.escapeShellArgs syncArgs}";
        TimeoutStartSec = "12h"; # the first fill downloads several GB
        Nice = 10;
        IOSchedulingClass = "idle";
        # sandboxing: only the two directories are writable
        NoNewPrivileges = true;
        PrivateTmp = true;
        PrivateDevices = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        ProtectKernelTunables = true;
        ProtectControlGroups = true;
        RestrictSUIDSGID = true;
        ReadWritePaths = [ cfg.dataDir cfg.stateDir ];
      };
    };

    systemd.timers.pkg-mirror-sync = {
      description = "Periodic package source mirror sync";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnBootSec = "2min";
        OnUnitActiveSec = cfg.interval;
        RandomizedDelaySec = "5min";
      };
    };

    services.nginx = mkIf cfg.nginx.enable {
      enable = true;
      recommendedOptimisation = true;
      virtualHosts."pkg-mirror" = {
        default = true;
        serverName = "_";
        listen = map (addr: { inherit addr; port = cfg.nginx.port; }) cfg.nginx.listenAddresses;
        root = cfg.dataDir;
        extraConfig = "autoindex off;";
        locations."/".extraConfig = "try_files $uri =404;";
        locations."= /status.json" = {
          alias = "${cfg.stateDir}/status.json";
          extraConfig = ''
            default_type application/json;
            add_header Cache-Control "no-store";
          '';
        };
        locations."~ ^/\\.".return = "404"; # never serve bookkeeping or dotfiles
      };
    };

    networking.firewall.allowedTCPPorts = mkIf (cfg.nginx.enable && cfg.openFirewall) [ cfg.nginx.port ];
  };
}
