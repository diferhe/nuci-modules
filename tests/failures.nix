{
  # two sections end up under the same nuci key
  name-clash = {
    openwrt.network.interface.lan.proto = "dhcp";
    openwrt.network.device.lan.name = "br-lan";
  };
  named-vs-anonymous-clash = {
    openwrt.network.interface.device.proto = "dhcp";
    openwrt.network.device = [ { name = "br-lan"; } ];
  };
  invalid-section-name = {
    openwrt.network.interface.br-lan.proto = "dhcp";
  };
  unknown-proto = {
    openwrt.network.interface.lan.proto = "dhcpp";
  };
  wrong-option-type = {
    openwrt.network.interface.lan.mtu = "1500";
  };
  missing-required-option = {
    openwrt.network.device = [ { type = "bridge"; } ];
  };
  # one section type must be all named or all anonymous
  mixed-named-and-anonymous = {
    imports = [
      { openwrt.network.device = [ { name = "a"; } ]; }
      { openwrt.network.device.b.name = "b"; }
    ];
  };
}
