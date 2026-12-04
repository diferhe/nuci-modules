# Typed `openwrt.<config>.<type>.<name>` (named) and `openwrt.<config>."@<type>"`
# (anonymous) sections translated into nuci's untyped `uci.settings`:
#
#   openwrt.network.interface.lan = { proto = "dhcp"; };
#   openwrt.network."@device" = [ { name = "br-lan"; } ];
# becomes
#   uci.settings.network.lan = { _type = "interface"; proto = "dhcp"; };
#   uci.settings.network.device = [ { _type = "device"; name = "br-lan"; } ];
#
# A section type is either named or anonymous within one config, never both:
# nuci addresses anonymous sections as `@type[N]`, and UCI counts named
# sections of that type in N too, so mixing them makes nuci write the
# anonymous sections' options into the named ones.
#
# nuci replaces exactly the sections it is given: a named section is deleted
# and rewritten; for a type given as "@type", every section of that type on
# the router (named ones included) is deleted and the list is written in its
# place. Everything else on the router is left untouched.
{ lib, config, ... }:
let
  uci = import ../lib.nix { inherit lib; };

  dropNulls = lib.filterAttrs (_: v: v != null);

  # One config package -> list of { key, origin, value } for nuci.
  entriesOf =
    cfgName: types:
    lib.concatLists (
      lib.mapAttrsToList (
        key: sections:
        let
          anonymous = lib.hasPrefix "@" key;
          type = lib.removePrefix "@" key;
        in
        if anonymous then
          lib.throwIfNot (lib.isList sections)
            ''openwrt.${cfgName}."${key}": anonymous sections must be a list: "${key}" = [ { … } ]''
            (
              lib.optional (sections != [ ]) {
                key = type;
                origin = ''openwrt.${cfgName}."${key}"'';
                value = map (s: { _type = type; } // dropNulls s) sections;
              }
            )
        else if lib.isList sections then
          throw ''openwrt.${cfgName}.${key}: a list means anonymous sections, write openwrt.${cfgName}."@${key}" = [ … ] (or named sections: ${key}.<name> = { … })''
        else
          lib.mapAttrsToList (
            name: s:
            lib.throwIfNot (uci.validSectionName name)
              "openwrt.${cfgName}.${type}.${name}: invalid UCI section name `${name}` (allowed: [a-zA-Z_][a-zA-Z0-9_]*)"
              {
                key = name;
                origin = "openwrt.${cfgName}.${type}.${name}";
                value = {
                  _type = type;
                }
                // dropNulls s;
              }
          ) sections
      ) types
    );

  toSettings =
    cfgName: types:
    let
      entries = entriesOf cfgName types;
      byKey = lib.groupBy (e: e.key) entries;
      clashes = lib.filterAttrs (_: es: lib.length es > 1) byKey;
      mixed = lib.filter (
        t: lib.hasAttr "@${t}" types && types."@${t}" != [ ] && lib.isAttrs types.${t} && types.${t} != { }
      ) (lib.attrNames types);
    in
    lib.throwIf (mixed != [ ]) (
      lib.concatMapStrings (t: ''
        openwrt.${cfgName}: section type `${t}` is used both named (${lib.concatStringsSep ", " (lib.attrNames types.${t})}) and anonymous ("@${t}").
        UCI counts named sections in `@${t}[N]`, so nuci would write the anonymous sections into the named ones.
        Use only "@${t}" = [ … ] or only named ${t}.<name> sections.
      '') mixed
    )
    (
      lib.throwIf (clashes != { }) ''
        openwrt.${cfgName}: these definitions map to the same nuci key
        (a named section must not share its name with another named section, or with the type of anonymous sections):
        ${lib.concatStringsSep "\n" (
          lib.mapAttrsToList (k: es: "  ${k}: ${lib.concatMapStringsSep ", " (e: e.origin) es}") clashes
        )}
      '' (lib.mapAttrs (_: es: (lib.head es).value) byKey)
    );
in
{
  imports = [
    ./network
    ./firewall
    ./dhcp
    ./wireless
  ];

  options.openwrt = lib.mkOption {
    type = lib.types.submodule {
      freeformType = lib.types.attrsOf (lib.types.attrsOf uci.freeformSections);
    };
    default = { };
    description = ''
      UCI configuration: `<config>.<type>.<name> = { … }` for named sections and
      `<config>."@<type>" = [ { … } ]` for anonymous ones. Section types with a
      typed module get checked options; everything else is accepted as-is.
      Use a nuci `@name@` placeholder for secrets.
    '';
    example = {
      network.interface.lan = {
        device = "br-lan";
        proto = "static";
        ipaddr = "192.168.1.1/24";
      };
      network."@device" = [
        {
          name = "br-lan";
          type = "bridge";
          ports = [
            "lan1"
            "lan2"
          ];
        }
      ];
    };
  };

  # Cross-section checks of the typed modules (like NixOS `assertions`),
  # enforced when nuci reads `uci.settings`.
  options.openwrtAssertions = lib.mkOption {
    type = lib.types.listOf (
      lib.types.submodule {
        options.assertion = lib.mkOption { type = lib.types.bool; };
        options.message = lib.mkOption { type = lib.types.str; };
      }
    );
    default = [ ];
    internal = true;
  };

  config.uci.settings =
    let
      failed = map (a: a.message) (lib.filter (a: !a.assertion) config.openwrtAssertions);
    in
    lib.throwIf (failed != [ ]) "\nFailed assertions:\n${lib.concatMapStrings (m: "- ${m}\n") failed}" (
      lib.filterAttrs (_: v: v != { }) (lib.mapAttrs toSettings config.openwrt)
    );
}
