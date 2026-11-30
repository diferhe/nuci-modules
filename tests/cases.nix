{
  router = {
    modules = [
      {
        openwrt.network = {
          globals.globals.ula_prefix = "fd10::/48";

          device = [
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

          bridge-vlan = [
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

          route = [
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
          wireguard_wg0 = [ { public_key = "abc"; } ];
        };

        # config package without typed modules
        openwrt.dhcp = {
          dnsmasq = [ { domain = "lan"; } ];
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

  # Definitions from several modules merge; raw uci.settings still works next to openwrt.*.
  merging = {
    modules = [
      { openwrt.network.interface.lan.proto = "dhcp"; }
      { openwrt.network.interface.lan.device = "br-lan"; }
      # Anonymous sections from several modules are concatenated in an order
      # that does not follow file order; pin it with mkBefore/mkAfter/mkOrder
      # where order matters (rules, firewall redirects, ...).
      { openwrt.network.device = [ { name = "b"; } ]; }
      (
        { lib, ... }:
        {
          openwrt.network.device = lib.mkBefore [ { name = "a"; } ];
        }
      )
      {
        uci.settings.firewall.defaults = {
          _type = "defaults";
          input = "REJECT";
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
      firewall.defaults = {
        _type = "defaults";
        input = "REJECT";
      };
    };
  };

  # Nothing defined -> nothing handed to nuci (no empty configs or lists).
  empty = {
    modules = [
      {
        openwrt.network.device = [ ];
        openwrt.dhcp = { };
      }
    ];
    expected = { };
  };
}
