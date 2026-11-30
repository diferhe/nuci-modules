{
  router = {
    modules = [
      {
        openwrt.network = {
          globals.globals.ula_prefix = "fd10::/48";

          "@device" = [
            {
              name = "br-lan";
              type = "bridge";
              ports = [
                "lan1"
                "lan2"
              ];
              stp = true; # not declared: passes through untyped
            }
          ];

          "@bridge-vlan" = [
            {
              device = "br-lan";
              vlan = 10;
              ports = [
                "lan1:u*"
                "lan2:t"
              ];
            }
          ];

          interface.lan = {
            device = "br-lan.10";
            proto = "static";
            ipaddr = "192.168.10.1";
            netmask = "255.255.255.0";
            ipv6 = null; # null means unset
          };
          interface.wan = {
            device = "wan";
            proto = "pppoe";
            username = "@wan_user@";
            password = "@wan_pass@";
          };

          "@route" = [
            {
              interface = "lan";
              target = "10.0.0.0/8";
              gateway = "192.168.10.2";
            }
          ];
          rule.vpn = {
            src = "192.168.10.0/24";
            lookup = "100";
          };

          # section type without a typed module
          "@wireguard_wg0" = [ { public_key = "abc"; } ];
        };

        openwrt.dhcp = {
          "@dnsmasq" = [
            {
              domain = "lan";
              notinterface = [ "wan" ];
            }
          ];
          host.nas = {
            name = "nas";
            mac = "aa:bb:cc:dd:ee:ff";
            ip = "192.168.10.5";
          };
        };
      }
    ];

    expected = {
      network = {
        globals = {
          _type = "globals";
          ula_prefix = "fd10::/48";
        };
        device = [
          {
            _type = "device";
            name = "br-lan";
            type = "bridge";
            ports = [
              "lan1"
              "lan2"
            ];
            stp = true;
          }
        ];
        bridge-vlan = [
          {
            _type = "bridge-vlan";
            device = "br-lan";
            vlan = 10;
            ports = [
              "lan1:u*"
              "lan2:t"
            ];
          }
        ];
        lan = {
          _type = "interface";
          device = "br-lan.10";
          proto = "static";
          ipaddr = "192.168.10.1";
          netmask = "255.255.255.0";
        };
        wan = {
          _type = "interface";
          device = "wan";
          proto = "pppoe";
          username = "@wan_user@";
          password = "@wan_pass@";
        };
        route = [
          {
            _type = "route";
            interface = "lan";
            target = "10.0.0.0/8";
            gateway = "192.168.10.2";
          }
        ];
        vpn = {
          _type = "rule";
          src = "192.168.10.0/24";
          lookup = "100";
        };
        wireguard_wg0 = [
          {
            _type = "wireguard_wg0";
            public_key = "abc";
          }
        ];
      };
      dhcp = {
        dnsmasq = [
          {
            _type = "dnsmasq";
            domain = "lan";
            notinterface = [ "wan" ];
          }
        ];
        nas = {
          _type = "host";
          name = "nas";
          mac = "aa:bb:cc:dd:ee:ff";
          ip = "192.168.10.5";
        };
      };
    };
  };

  # Named and anonymous sections of one type side by side.
  firewall = {
    modules = [
      {
        openwrt.firewall = {
          "@defaults" = [
            {
              input = "REJECT";
              forward = "REJECT";
              synflood_protect = true;
            }
          ];
          "@zone" = [
            {
              name = "lan";
              network = [ "lan" ];
              input = "ACCEPT";
            }
          ];
          zone.docker = {
            name = "docker";
            input = "ACCEPT";
          };
          "@forwarding" = [
            {
              src = "lan";
              dest = "wan";
            }
          ];
          "@rule" = [
            {
              name = "Allow-Ping";
              src = "wan";
              proto = "icmp";
              icmp_type = "echo-request";
              target = "ACCEPT";
            }
          ];
          "@redirect" = [
            {
              name = "ssh";
              src = "wan";
              src_dport = 2222;
              dest = "lan";
              dest_ip = "192.168.1.98";
              dest_port = 22;
              target = "DNAT";
            }
          ];
          # untyped section type
          include.custom = {
            path = "/etc/firewall.user";
            fw4_compatible = true;
          };
        };
      }
    ];
    expected.firewall = {
      defaults = [
        {
          _type = "defaults";
          input = "REJECT";
          forward = "REJECT";
          synflood_protect = true;
        }
      ];
      zone = [
        {
          _type = "zone";
          name = "lan";
          network = [ "lan" ];
          input = "ACCEPT";
        }
      ];
      docker = {
        _type = "zone";
        name = "docker";
        input = "ACCEPT";
      };
      forwarding = [
        {
          _type = "forwarding";
          src = "lan";
          dest = "wan";
        }
      ];
      rule = [
        {
          _type = "rule";
          name = "Allow-Ping";
          src = "wan";
          proto = "icmp";
          icmp_type = "echo-request";
          target = "ACCEPT";
        }
      ];
      redirect = [
        {
          _type = "redirect";
          name = "ssh";
          src = "wan";
          src_dport = 2222;
          dest = "lan";
          dest_ip = "192.168.1.98";
          dest_port = 22;
          target = "DNAT";
        }
      ];
      custom = {
        _type = "include";
        path = "/etc/firewall.user";
        fw4_compatible = true;
      };
    };
  };

  # Definitions from several modules merge; raw uci.settings still works next to openwrt.*.
  merging = {
    modules = [
      { openwrt.network.interface.lan.proto = "dhcp"; }
      { openwrt.network.interface.lan.device = "br-lan"; }
      # Anonymous sections from several modules are concatenated in an order
      # that does not follow file order; pin it with mkBefore/mkAfter/mkOrder
      # where order matters (rules, firewall redirects, ...).
      { openwrt.network."@device" = [ { name = "b"; } ]; }
      (
        { lib, ... }:
        {
          openwrt.network."@device" = lib.mkBefore [ { name = "a"; } ];
        }
      )
      {
        uci.settings.system.ntp = {
          _type = "timeserver";
          enabled = true;
        };
      }
    ];
    expected = {
      network = {
        lan = {
          _type = "interface";
          proto = "dhcp";
          device = "br-lan";
        };
        device = [
          {
            _type = "device";
            name = "a";
          }
          {
            _type = "device";
            name = "b";
          }
        ];
      };
      system.ntp = {
        _type = "timeserver";
        enabled = true;
      };
    };
  };

  # Nothing defined -> nothing handed to nuci (no empty configs or lists).
  empty = {
    modules = [
      {
        openwrt.network."@device" = [ ];
        openwrt.dhcp = { };
        openwrt.custom."@thing" = [ ];
      }
    ];
    expected = { };
  };

  # MediaTek SDK MLO: one wifi-mld + one member wifi-iface per radio, plus a
  # legacy per-band network.
  wifi-mtk-mlo = {
    modules = [
      {
        openwrt.wireless = {
          wifi-device.radio0 = {
            type = "mac80211";
            band = "2g";
            channel = 11;
            htmode = "EHT20";
            country = "PL";
            noscan = true;
          };
          wifi-device.radio2 = {
            type = "mac80211";
            band = "6g";
            channel = 65;
            htmode = "EHT160";
            mbssid = 1;
          };
          wifi-mld.ap_mld_1 = {
            mld_id = 1;
            ifname = "ap-mld-1";
            ssid = "home";
            key = "@wifi_key_mld@";
            encryption_rsno_2 = "sae-ext";
            sae_pwe = 2;
          };
          wifi-iface = {
            mld_2g = {
              device = "radio0";
              network = "lan";
              mode = "ap";
              mld_id = 1;
              encryption = "psk2";
              encryption_rsno = "sae";
              ieee80211w = 1;
            };
            mld_6g = {
              device = "radio2";
              network = "lan";
              mode = "ap";
              mld_id = 1;
              encryption = "sae";
              ieee80211w = 2;
            };
            legacy_2g = {
              device = "radio0";
              network = "lan";
              mode = "ap";
              ssid = "home 2.4"; # spaces are fine outside wifi-mld
              encryption = "psk2";
              key = "@wifi_key_2g@";
              vif_txpower = 15; # untyped option passes through
            };
          };
        };
      }
    ];
    expected.wireless = {
      radio0 = {
        _type = "wifi-device";
        type = "mac80211";
        band = "2g";
        channel = 11;
        htmode = "EHT20";
        country = "PL";
        noscan = true;
      };
      radio2 = {
        _type = "wifi-device";
        type = "mac80211";
        band = "6g";
        channel = 65;
        htmode = "EHT160";
        mbssid = 1;
      };
      ap_mld_1 = {
        _type = "wifi-mld";
        mld_id = 1;
        ifname = "ap-mld-1";
        ssid = "home";
        key = "@wifi_key_mld@";
        encryption_rsno_2 = "sae-ext";
        sae_pwe = 2;
      };
      mld_2g = {
        _type = "wifi-iface";
        device = "radio0";
        network = "lan";
        mode = "ap";
        mld_id = 1;
        encryption = "psk2";
        encryption_rsno = "sae";
        ieee80211w = 1;
      };
      mld_6g = {
        _type = "wifi-iface";
        device = "radio2";
        network = "lan";
        mode = "ap";
        mld_id = 1;
        encryption = "sae";
        ieee80211w = 2;
      };
      legacy_2g = {
        _type = "wifi-iface";
        device = "radio0";
        network = "lan";
        mode = "ap";
        ssid = "home 2.4";
        encryption = "psk2";
        key = "@wifi_key_2g@";
        vif_txpower = 15;
      };
    };
  };

  # Upstream OpenWrt MLO: one wifi-iface over several radios.
  wifi-upstream-mlo = {
    modules = [
      {
        openwrt.wireless."@wifi-iface" = [
          {
            device = [
              "radio0"
              "radio1"
            ];
            mlo = true;
            mode = "ap";
            network = "lan";
            ssid = "home";
            encryption = "sae";
            key = "@wifi_key@";
          }
        ];
      }
    ];
    expected.wireless.wifi-iface = [
      {
        _type = "wifi-iface";
        device = [
          "radio0"
          "radio1"
        ];
        mlo = true;
        mode = "ap";
        network = "lan";
        ssid = "home";
        encryption = "sae";
        key = "@wifi_key@";
      }
    ];
  };
}
