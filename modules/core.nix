# Typed `openwrt.<config>.<type>.<name>` (or `openwrt.<config>.<type> = [ … ]`)
# translated into nuci's untyped `uci.settings`:
#
#   openwrt.network.interface.lan = { proto = "dhcp"; };
#   openwrt.network.device = [ { name = "br-lan"; } ];
# becomes
#   uci.settings.network.lan = { _type = "interface"; proto = "dhcp"; };
#   uci.settings.network.device = [ { _type = "device"; name = "br-lan"; } ];
#
# nuci replaces exactly the sections it is given (a named section is deleted
# and rewritten, all anonymous sections of a listed type are deleted and
# rewritten); everything else on the router is left untouched.
{ lib, config, ... }:
let
  uci = import ../lib.nix { inherit lib; };

  dropNulls = lib.filterAttrs (_: v: v != null);

  # One config package -> list of { key, origin, value } for nuci.
  entriesOf =
    cfgName: types:
    lib.concatLists (
      lib.mapAttrsToList (
        type: sections:
        if lib.isList sections then
          lib.optional (sections != [ ]) {
            key = type;
            origin = "openwrt.${cfgName}.${type} (anonymous)";
            value = map (s: { _type = type; } // dropNulls s) sections;
          }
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
    in
    lib.throwIf (clashes != { }) ''
      openwrt.${cfgName}: these definitions map to the same nuci key
      (a named section must not share its name with another section or with an anonymous section type):
      ${lib.concatStringsSep "\n" (
        lib.mapAttrsToList (k: es: "  ${k}: ${lib.concatMapStringsSep ", " (e: e.origin) es}") clashes
      )}
    '' (lib.mapAttrs (_: es: (lib.head es).value) byKey);
in
{
  imports = [ ./network ];

  options.openwrt = lib.mkOption {
    type = lib.types.submodule {
      freeformType = lib.types.attrsOf (lib.types.attrsOf uci.freeformSections);
    };
    default = { };
    description = ''
      UCI configuration as `<config>.<section type>.<section name> = { … }` for
      named sections, or `<config>.<section type> = [ { … } ]` for anonymous
      ones. Section types with a typed module get checked options; everything
      else is accepted as-is. Use a nuci `@name@` placeholder for secrets.
    '';
    example = {
      network.interface.lan = {
        device = "br-lan";
        proto = "static";
        ipaddr = "192.168.1.1/24";
      };
      network.device = [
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

  config.uci.settings = lib.filterAttrs (_: v: v != { }) (lib.mapAttrs toSettings config.openwrt);
}
