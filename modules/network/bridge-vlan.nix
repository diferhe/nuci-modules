{ lib, ... }:
let
  uci = import ../../lib.nix { inherit lib; };
in
{
  options.openwrt.network.bridge-vlan =
    with lib;
    mkOption {
      type = uci.sections (
        uci.section {
          options = {
            device = mkOption {
              type = types.str;
              example = "br-lan";
              description = "The bridge device to which the VLANs will be applied.";
            };
            vlan = mkOption {
              type = types.int;
              example = 1;
              description = "The VLAN ID to assign to the bridge.";
            };
            ports = mkOption {
              type = types.nullOr (types.listOf types.str);
              default = null;
              example = [
                "lan1:t"
                "lan2:u*"
              ];
              description = ''
                List of ports to add to the bridge VLAN.
                Each port may be suffixed with `:t` to mark it as tagged, or `:u` to mark it as untagged.
                An asterisk (`*`) may be appended to indicate that the port is the PVID (default VLAN) for untagged traffic.
              '';
            };
          };
        }
      );
      default = { };
      description = "VLAN filtering on bridge devices (DSA).";
    };
}
