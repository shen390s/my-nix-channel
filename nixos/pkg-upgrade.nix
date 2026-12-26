# NixOS module: the upgrade server. A timer runs `pkg-upgrade --run`, which follows the channel
# repository, builds newer upstream versions of the packages marked `"auto": true` and publishes the
# result (upgrades.json plus candidate patches and build logs) for `pkg-update --check --server`.
#
#   services.pkg-upgrade = {
#     enable = true;
#     repository.url = "https://github.com/shen390s/my-nix-channel.git";
#     publishDir = "/data/bigstore/pkg-mirror/_upgrades";   # the mirror serves this at /_upgrades/
#   };
#
# Nothing is ever committed to the repository (applying an upgrade is `pkg-update --apply PKG` followed
# by your own commit). Built outputs are pushed to an Attic cache when `attic` is configured below and its
# token file exists; otherwise the cycle is a dry run that builds and reports.
#
# The machine needs a working nix daemon and enough CPU for the builds (run it on a builder host, not
# in an unprivileged container: the Nix sandbox needs kernel namespaces).
{ config, lib, pkgs, ... }:

let
  inherit (lib) mkEnableOption mkIf mkOption types;
  cfg = config.services.pkg-upgrade;

  args =
    [ "--run" "--git" cfg.repository.url "--branch" cfg.repository.branch
      "--state-dir" cfg.stateDir "--publish-dir" cfg.publishDir
      "--timeout" (toString cfg.timeoutPerPackage) "--retry-failed-after" cfg.retryFailedAfter ]
    ++ lib.optionals (cfg.maxPerRun > 0) [ "--max" (toString cfg.maxPerRun) ]
    ++ lib.optionals (cfg.nixArgs != "") [ "--nix-args" cfg.nixArgs ]
    ++ lib.optionals (cfg.mirrorsJson != null) [ "--mirrors-json" (toString cfg.mirrorsJson) ]
    ++ lib.optional cfg.all "--all"
    ++ lib.optionals (cfg.attic.server != null) (
      [ "--attic-server" cfg.attic.server "--attic-cache" cfg.attic.cache ]
      ++ lib.optionals (cfg.attic.tokenFile != null) [ "--attic-token-file" (toString cfg.attic.tokenFile) ])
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
  options.services.pkg-upgrade = {
    enable = mkEnableOption "the package upgrade server (build newer versions, publish the result)";

    package = mkOption {
      type = types.package;
      description = "The package providing pkg-upgrade (set by the flake's nixosModules.pkg-upgrade).";
    };

    repository = {
      url = mkOption {
        type = types.str;
        example = "https://github.com/shen390s/my-nix-channel.git";
        description = "Repository to follow. A scratch clone is kept in stateDir; the repository itself is never written to.";
      };
      branch = mkOption { type = types.str; default = "master"; description = "Branch to follow."; };
    };

    stateDir = mkOption {
      type = types.path;
      default = "/var/lib/pkg-upgrade";
      description = "Scratch clone, lock and caches. Keep it on local disk.";
    };

    publishDir = mkOption {
      type = types.path;
      default = "/var/lib/pkg-upgrade/publish";
      example = "/data/bigstore/pkg-mirror/_upgrades";
      description = ''
        Where upgrades.json, candidates/<pkg>/<version>/{patch.diff,meta.json,build.log} are written.
        Point it into the mirror's directory to have the mirror serve it as /_upgrades/upgrades.json.
      '';
    };

    manageDirectories = mkOption {
      type = types.bool;
      default = true;
      description = ''
        Create publishDir owned by the service user. Turn it off when publishDir is an NFS directory
        prepared elsewhere (a chown there fails); the service then writes into it as "other", so it has
        to be writable. stateDir is always created.
      '';
    };

    user = mkOption { type = types.str; default = "pkg-upgrade"; description = "User the cycle runs as."; };
    group = mkOption { type = types.str; default = "pkg-upgrade"; description = "Group the cycle runs as."; };

    interval = mkOption {
      type = types.str;
      default = "12h";
      description = "Time between cycles (systemd time span; the first cycle runs 10 minutes after boot).";
    };

    all = mkOption {
      type = types.bool;
      default = false;
      description = "Also build packages that are not marked \"auto\": true in their meta.json.";
    };

    maxPerRun = mkOption {
      type = types.ints.unsigned;
      default = 0;
      description = "Build at most this many packages per cycle (0 = no limit).";
    };

    timeoutPerPackage = mkOption {
      type = types.ints.positive;
      default = 10800;
      description = "Seconds one package may take (update, build and smoke test).";
    };

    retryFailedAfter = mkOption {
      type = types.str;
      default = "24h";
      description = "A package that failed for an upstream version is built again after this long (or when upstream moves on).";
    };

    nixArgs = mkOption {
      type = types.str;
      default = "";
      example = "--builders ''";
      description = "Extra `nix build` arguments (for example --builders '' to build on this machine only).";
    };

    mirrorsJson = mkOption {
      type = types.nullOr types.path;
      default = null;
      description = "A mirrors.json copied into the scratch clone, so the builder fetches sources through the LAN mirror.";
    };

    proxy = mkOption {
      type = types.nullOr types.str;
      default = null;
      example = "http://172.16.1.1:8118";
      description = "HTTP proxy for upstream lookups and downloads.";
    };

    noProxy = mkOption { type = types.str; default = "localhost,127.0.0.1"; description = "Hosts that bypass the proxy."; };

    environmentFile = mkOption {
      type = types.nullOr types.path;
      default = null;
      description = "Extra environment, e.g. GITHUB_TOKEN=... (the version lookups use the GitHub API).";
    };

    attic = {
      server = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "https://attic.shenrs.eu";
        description = ''
          Attic server to push the outputs of the packages that built (and passed their smoke test) to, so
          that `pkg-update --apply/--update` finds them there instead of rebuilding. null: dry run.
        '';
      };
      cache = mkOption {
        type = types.str;
        default = "nixos";
        description = "Cache on that server. Attic signs what is pushed with this cache's key.";
      };
      tokenFile = mkOption {
        type = types.nullOr types.path;
        default = null;
        example = "/etc/pkg-upgrade/attic_token";
        description = ''
          File with an Attic token that may push to the cache (a push-only token is enough), read at the start
          of every cycle. A path as a string, not a store path. When the file does not exist (yet) the cycle
          is a dry run and says so, so the file can be provided after the service started.
        '';
      };
    };

    extraArgs = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "Extra arguments for `pkg-upgrade --run`.";
    };

    timeout = mkOption {
      type = types.str;
      default = "24h";
      description = "How long one whole cycle may run before systemd stops it.";
    };
  };

  config = mkIf cfg.enable {
    users.users.${cfg.user} = {
      isSystemUser = true;
      group = cfg.group;
      home = cfg.stateDir;
    };
    users.groups.${cfg.group} = { };

    # lets `pkg-upgrade --status` and friends be run by hand: sudo -u pkg-upgrade pkg-upgrade --status --state-dir ...
    environment.systemPackages = [ cfg.package ];

    systemd.tmpfiles.rules =
      [ "d ${cfg.stateDir} 0755 ${cfg.user} ${cfg.group} -" ]
      ++ lib.optional cfg.manageDirectories "d ${cfg.publishDir} 0755 ${cfg.user} ${cfg.group} -";

    systemd.services.pkg-upgrade = {
      description = "Build newer versions of the channel's packages and publish the result";
      after = [ "network-online.target" "nix-daemon.service" ];
      wants = [ "network-online.target" ];
      environment = proxyEnv // {
        HOME = cfg.stateDir;
        XDG_CACHE_HOME = "${cfg.stateDir}/cache";
      };
      serviceConfig = {
        Type = "oneshot";
        User = cfg.user;
        Group = cfg.group;
        UMask = "0022";
        ExecStart = "${cfg.package}/bin/pkg-upgrade ${lib.escapeShellArgs args}";
        TimeoutStartSec = cfg.timeout;
        Nice = 10;
        IOSchedulingClass = "idle";
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectHome = true;
        ProtectKernelTunables = true;
        ProtectControlGroups = true;
        RestrictSUIDSGID = true;
      } // lib.optionalAttrs (cfg.environmentFile != null) { EnvironmentFile = cfg.environmentFile; };
    };

    systemd.timers.pkg-upgrade = {
      description = "Periodic package upgrade cycle";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnBootSec = "10min";
        OnUnitActiveSec = cfg.interval;
        RandomizedDelaySec = "10min";
      };
    };
  };
}
