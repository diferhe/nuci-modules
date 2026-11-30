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

  options.openwrt.network = uci.freeformConfig;
}
