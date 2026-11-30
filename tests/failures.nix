{
  # two sections end up under the same nuci key
  name-clash = {
    openwrt.network.interface.lan.proto = "dhcp";
    openwrt.network.device.lan.name = "br-lan";
  };
  named-vs-anonymous-clash = {
    openwrt.network.interface.device.proto = "dhcp";
    openwrt.network."@device" = [ { name = "br-lan"; } ];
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
    openwrt.network."@device" = [ { type = "bridge"; } ];
  };
  unknown-firewall-target = {
    openwrt.firewall."@rule" = [ { target = "ALLOW"; } ];
  };
  unknown-zone-policy = {
    openwrt.firewall."@zone" = [
      {
        name = "lan";
        input = "accept";
      }
    ];
  };
  # anonymous sections must use the "@type" key
  typed-list-without-at = {
    openwrt.network.device = [ { name = "br-lan"; } ];
  };
  untyped-list-without-at = {
    openwrt.custom.thing = [ { a = "b"; } ];
  };
  untyped-named-under-at = {
    openwrt.custom."@thing".x.a = "b";
  };
}
