{ lib }:
let
  inherit (lib) types mkOption;
in
rec {
  # A UCI option value: a scalar or a list of scalars (`list` in UCI).
  # Secrets are plain strings holding a nuci `@name@` placeholder.
  scalar = types.oneOf [
    types.str
    types.int
    types.bool
  ];
  value = types.either scalar (types.listOf scalar);

  # Common option value shapes.
  strOrList = types.either types.str (types.listOf types.str);
  port = types.either types.port types.str; # 22, "8000-8080", "80 443"

  # Options nobody declared yet still pass through untyped; `null` means
  # "unset" and is dropped before handing the section to nuci.
  sectionFreeform = types.attrsOf (types.nullOr value);

  # One UCI section. `module` is a submodule module (usually `{ options = …; }`),
  # merged with the freeform escape hatch.
  section =
    module:
    types.submodule [
      { freeformType = sectionFreeform; }
      module
    ];

  # Section types without a typed module: named sections under `<type>`,
  # anonymous ones under `"@<type>"` (checked when translating, see core.nix).
  freeformSections = types.either (types.attrsOf (section { })) (types.listOf (section { }));

  # Options for one typed section type, to put under `openwrt.<config>`:
  #   <type>     named sections     { <name> = { … }; }
  #   "@<type>"  anonymous sections [ { … } ]
  #
  #   options.openwrt.network = uci.sectionOptions "interface" {
  #     description = "…";
  #     options = { proto = mkOption { … }; };
  #   };
  sectionOptions =
    type:
    {
      description,
      options,
      example ? null,
    }:
    let
      sectionType = section { inherit options; };
    in
    {
      ${type} = mkOption (
        {
          type = types.attrsOf sectionType;
          default = { };
          description = ''${description} (named sections; anonymous ones go in `"@${type}"`).'';
        }
        // lib.optionalAttrs (example != null) { inherit example; }
      );
      "@${type}" = mkOption {
        type = types.listOf sectionType;
        default = [ ];
        description = "${description} (anonymous sections, `@${type}[i]` in UCI).";
      };
    };

  # Declares `openwrt.<config>` so that section types without a typed module
  # still pass through untyped; typed modules add options next to it.
  freeformConfig = mkOption {
    type = types.submodule { freeformType = types.attrsOf freeformSections; };
    default = { };
  };

  # Named sections in UCI: letters, digits and `_`, not starting with a digit.
  validSectionName = name: builtins.match "[a-zA-Z_][a-zA-Z0-9_]*" name != null;
}
