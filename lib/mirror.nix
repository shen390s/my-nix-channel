# Mirror-aware source fetchers, configured by ../mirrors.json.
#
# fetchurl, fetchzip and fetchFromGitHub get the same arguments as in nixpkgs.
# A source URL matching a rule in mirrors.json is downloaded from the mirrors
# first and from the original URL last (Nix's fetchurl tries `urls` in order).
# With no matching rule the arguments are passed through untouched, so the
# derivation (and its store path) is identical to a plain nixpkgs fetch.
{ pkgs }:
let
  inherit (pkgs) lib;

  cfg = builtins.fromJSON (builtins.readFile ../mirrors.json);
  rewrites = cfg.rewrites or [ ];

  expandUrl =
    url:
    let
      rule = lib.findFirst (r: lib.hasPrefix r.from url) null rewrites;
      mirrored = map (m: m + lib.removePrefix rule.from url) rule.to;
      original = rule.original or "last";
    in
    if rule == null then
      [ url ]
    else if original == "first" then
      [ url ] ++ mirrored
    else if original == "never" && mirrored != [ ] then
      mirrored
    else
      mirrored ++ [ url ];

  # The attribute NAMES of the result must not depend on the URLs: fetchzip and
  # fetchFromGitHub pass fixed-point arguments, so only values may differ.
  expandArgs =
    args:
    let
      given = if (args.urls or [ ]) != [ ] then args.urls else [ (args.url or "") ];
      out = lib.unique (lib.concatMap (u: if u == "" then [ ] else expandUrl u) given);
      changed = out != given && out != [ ];
    in
    args
    // {
      url = if changed then "" else args.url or "";
      urls = if changed then out else args.urls or [ ];
    };

  # nixpkgs' fetchers take either an attrset or a fixed-point function (final: { ... }).
  expandAny = args: if lib.isFunction args then (final: expandArgs (args final)) else expandArgs args;

  wrap = orig: if !enabled then orig else {
    __functor = _: args: orig (expandAny args);
    override = o: wrap (orig.override o);
  };

  enabled = rewrites != [ ] || (cfg.hashedMirrors or [ ]) != [ ];

  baseFetchurl =
    if (cfg.hashedMirrors or [ ]) == [ ] then
      pkgs.fetchurl
    else
      pkgs.fetchurl.override { hashedMirrors = [ "https://tarballs.nixos.org" ] ++ cfg.hashedMirrors; };

  fetchurl = wrap baseFetchurl;
  # fetchzip (and so fetchFromGitHub) names its output from the original URL and
  # hands the download to this wrapped fetchurl, which adds the mirrors.
  fetchzip = pkgs.fetchzip.override { inherit fetchurl; };
  fetchFromGitHub = pkgs.fetchFromGitHub.override { inherit fetchzip; };
in
{
  inherit fetchurl fetchzip fetchFromGitHub expandUrl;
  inherit enabled;
}
