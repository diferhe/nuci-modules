# nuci-modules

Typed OpenWrt UCI options under `openwrt.*` for
[nuci / openwrt-nix](https://github.com/lonerOrz/openwrt-nix).

nuci's own `uci.settings` is untyped JSON keyed by section name
(`network.lan = { _type = "interface"; … }`). This repository adds typed options
keyed by section type and name, and translates them into `uci.settings`:

```nix
openwrt.network.interface.lan = { device = "br-lan"; proto = "static"; ipaddr = "192.168.1.1/24"; };
openwrt.network."@device" = [ { name = "br-lan"; type = "bridge"; ports = [ "lan1" "lan2" ]; } ];
```

becomes

```nix
uci.settings.network.lan = { _type = "interface"; device = "br-lan"; proto = "static"; ipaddr = "192.168.1.1/24"; };
uci.settings.network.device = [ { _type = "device"; name = "br-lan"; type = "bridge"; ports = [ "lan1" "lan2" ]; } ];
```

## Rules

- `openwrt.<config>.<type>.<name> = { … }` is a named section (`network.lan`);
  `openwrt.<config>."@<type>" = [ … ]` are anonymous sections (`network.@device[0]`),
  the same notation UCI uses. Within one config a section type is either named
  or anonymous, not both (rejected at evaluation time): nuci addresses
  anonymous sections as `@type[N]`, UCI counts named sections of that type in
  `N` too, and nuci would write the anonymous sections' options into the
  named ones.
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
  and rewritten; for a type given as `"@type"`, every section of that type on
  the router, named ones included, is deleted and the list is written in its
  place. Anything else on the router stays as it is.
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

- `network`: `globals`, `device`, `bridge-vlan`, `interface`, `route`, `rule`, `rule6`
- `firewall`: `defaults`, `zone`, `forwarding`, `rule`, `redirect`
- `dhcp`: `dnsmasq` (common options), `dhcp`, `host`, `domain`, `odhcpd`
- `wireless`: `wifi-device`, `wifi-iface`, `wifi-mld` (MediaTek SDK MLO), with
  checks for MLO setups: `wifi-mld` sections are named and have unique
  `mld_id`s (1–16), every `mld_id` used by an interface exists, at most 3
  links per MLD, member radios use an `EHT*` htmode, and `wifi-mld` values
  contain no spaces (the MediaTek driver script splits them on whitespace).
  Upstream OpenWrt MLO (`mlo = true` with `device` listing radios) is typed too.

Cross-section checks are collected in `openwrtAssertions` and fail the
evaluation with all messages at once.

## Caveats (nuci)

- **`nuci diff` over-reports removals.** It compares whole config files, while
  `nuci deploy` only replaces the sections you declare. Sections you leave
  unmanaged show up as "to remove" in the diff, but a deploy does not touch
  them. `nuci compile` shows the exact commands a deploy runs.
- **Sections cannot be removed declaratively.** Leaving a named section out
  of the config leaves it on the router. Removing it with `uci.rawUci` (e.g.
  `"uci delete network.old"`) is not idempotent: the next deploy fails because
  the section is gone. Remove such sections once by hand.

## Tests

`nix flake check` evaluates `tests/cases.nix` (expected `uci.settings`) and
`tests/failures.nix` (configurations that must be rejected).

## License

MIT, see `LICENSE`. Option descriptions are adapted from the
[OpenWrt wiki](https://openwrt.org/docs/guide-user/network/network_configuration).
