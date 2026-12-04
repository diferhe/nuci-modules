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
  # one type both named and anonymous (nuci's @type[N] would hit the named ones)
  mixed-named-and-anonymous = {
    openwrt.firewall.zone.docker.name = "docker";
    openwrt.firewall."@zone" = [ { name = "lan"; } ];
  };
  mixed-named-and-anonymous-untyped = {
    openwrt.fstab.mount.extroot.target = "/overlay";
    openwrt.fstab."@mount" = [ { target = "/mnt/data"; } ];
  };
  untyped-list-without-at = {
    openwrt.custom.thing = [ { a = "b"; } ];
  };
  untyped-named-under-at = {
    openwrt.custom."@thing".x.a = "b";
  };

  # wireless
  bad-htmode = {
    openwrt.wireless.wifi-device.radio0.htmode = "EHT640";
  };
  mld-id-out-of-range = {
    openwrt.wireless.wifi-mld.m.mld_id = 17;
  };
  anonymous-wifi-mld = {
    openwrt.wireless."@wifi-mld" = [ { mld_id = 1; } ];
  };
  duplicate-mld-id = {
    openwrt.wireless.wifi-mld = {
      a.mld_id = 1;
      b.mld_id = 1;
    };
  };
  mld-member-without-wifi-mld = {
    openwrt.wireless.wifi-iface.x = {
      device = "radio0";
      mld_id = 2;
    };
  };
  mld-too-many-links = {
    openwrt.wireless = {
      wifi-mld.m.mld_id = 1;
      "@wifi-iface" =
        map
          (d: {
            device = d;
            mld_id = 1;
          })
          [
            "radio0"
            "radio1"
            "radio2"
            "radio3"
          ];
    };
  };
  mld-link-on-non-eht-radio = {
    openwrt.wireless = {
      wifi-device.radio0.htmode = "HE80";
      wifi-mld.m.mld_id = 1;
      wifi-iface.x = {
        device = "radio0";
        mld_id = 1;
      };
    };
  };
  mld-value-with-space = {
    openwrt.wireless.wifi-mld.m = {
      mld_id = 1;
      ssid = "my home";
    };
  };
}
