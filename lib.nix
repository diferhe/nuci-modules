{ lib }:
let
  inherit (lib) types;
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

  # All sections of one type: either named (`{ lan = {…}; }`) or anonymous
  # (`[ {…} {…} ]`). All definitions of one type must use the same form.
  sections = sectionType: types.either (types.attrsOf sectionType) (types.listOf sectionType);

  # Untyped section type, used for everything without a typed module.
  freeformSections = sections (section { });

  # Named sections in UCI: letters, digits and `_`, not starting with a digit.
  validSectionName = name: builtins.match "[a-zA-Z_][a-zA-Z0-9_]*" name != null;
}
