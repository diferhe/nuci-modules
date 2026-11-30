{ lib, ... }:
let
  uci = import ../../lib.nix { inherit lib; };
in
{
  imports = [
    ./globals.nix
    ./device.nix
    ./bridge-vlan.nix
    ./interface.nix
    ./route.nix
  ];

  # Section types under `network` without a typed module stay freeform.
  options.openwrt.network = lib.mkOption {
    type = lib.types.submodule { freeformType = lib.types.attrsOf uci.freeformSections; };
    default = { };
  };
}
