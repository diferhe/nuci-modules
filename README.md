# nuci-modules

Typed OpenWrt UCI options under `openwrt.*` for
[nuci / openwrt-nix](https://github.com/lonerOrz/openwrt-nix).

nuci's own `uci.settings` is untyped JSON keyed by section name
(`network.lan = { _type = "interface"; … }`). This repository adds typed options
keyed by section type and name, and translates them into `uci.settings`:

```nix
openwrt.network.interface.lan = { device = "br-lan"; proto = "static"; ipaddr = "192.168.1.1/24"; };
openwrt.network.device = [ { name = "br-lan"; type = "bridge"; ports = [ "lan1" "lan2" ]; } ];
```

becomes

```nix
uci.settings.network.lan = { _type = "interface"; device = "br-lan"; proto = "static"; ipaddr = "192.168.1.1/24"; };
uci.settings.network.device = [ { _type = "device"; name = "br-lan"; type = "bridge"; ports = [ "lan1" "lan2" ]; } ];
```

## Rules

- `openwrt.<config>.<type>.<name> = { … }` is a named section;
  `openwrt.<config>.<type> = [ … ]` are anonymous sections. A section type uses
  one form throughout.
- Section types with a typed module (see `modules/`) get checked options and
  documentation. Every section still accepts undeclared options, and
  undeclared configs and section types pass through untyped.
- `null` means unset; nothing is emitted for it.
- Secrets are nuci placeholders: `password = "@wan_pass@";`.
- Named section names must match `[a-zA-Z_][a-zA-Z0-9_]*`, and must not
  collide with another section's name or an anonymous section type in the same
  config (checked at evaluation time).
- Anonymous sections defined in several modules are concatenated in an order
  that does not follow file order. Use `lib.mkBefore` / `lib.mkAfter` /
  `lib.mkOrder` where order matters.
- nuci replaces exactly the sections it is given: a named section is deleted
  and rewritten, and all anonymous sections of a listed type are deleted and
  rewritten. Anything else on the router stays as it is.
- Raw `uci.settings`, `uci.packages`, `uci.files`, etc. remain available and
  merge with the generated settings.

## Use

```nix
# flake inputs
nuci-modules.url = "github:diferhe/nuci-modules";

# deploy script for a router
router = (nuci-modules.lib.writeUci pkgs ./router.nix).command;
```

`openwrtModules.default` can also be imported directly into anything that
evaluates nuci's module options (for example `buildFirmware`'s `configuration`).
`lib.evalSettings pkgs ./router.nix` returns the resulting `uci.settings` for
inspection.

## Typed so far

`network`: `globals`, `device`, `bridge-vlan`, `interface`, `route`, `rule`, `rule6`.

## Tests

`nix flake check` evaluates `tests/cases.nix` (expected `uci.settings`) and
`tests/failures.nix` (configurations that must be rejected).

## License

MIT, see `LICENSE`. Option descriptions are adapted from the
[OpenWrt wiki](https://openwrt.org/docs/guide-user/network/network_configuration).
