# firewall4 (fw4), see https://openwrt.org/docs/guide-user/firewall/firewall_configuration
{ lib, ... }:
let
  uci = import ../../lib.nix { inherit lib; };
  inherit (lib) mkOption types;

  opt =
    type: description:
    mkOption {
      type = types.nullOr type;
      default = null;
      inherit description;
    };
  req =
    type: description: example:
    mkOption { inherit type description example; };

  policy = types.enum [
    "ACCEPT"
    "REJECT"
    "DROP"
  ];
  family = types.enum [
    "ipv4"
    "ipv6"
    "any"
  ];

  # options shared by rule and redirect
  matchOptions = {
    name = opt types.str "Name, shown in LuCI and logs.";
    enabled = opt types.bool "Set to `false` to disable this section.";
    family = opt family "Restrict to an address family.";
    src = opt types.str "Source zone (`*` for any).";
    src_ip = opt uci.strOrList "Source address(es) or subnet(s); prefix `!` to negate.";
    src_mac = opt uci.strOrList "Source MAC address(es).";
    src_port = opt uci.port "Source port or range.";
    proto = opt uci.strOrList "Protocol(s): `tcp`, `udp`, `icmp`, `all`, a number, … (default `tcp udp`).";
    dest = opt types.str "Destination zone (`*` for any).";
    dest_port = opt uci.port "Destination port or range.";
    ipset = opt types.str "Match source/destination against an ipset.";
    mark = opt types.str "Match firewall mark (`0xFF` or `0x0/0x1`).";
    limit = opt types.str "Rate limit, e.g. `10/minute`.";
    limit_burst = opt types.int "Burst for `limit`.";
    extra = opt types.str "Extra nftables expression.";
    log = opt types.bool "Log matched packets.";
    log_limit = opt types.str "Rate limit for logging.";
  };
in
{
  imports = [ { options.openwrt.firewall = uci.freeformConfig; } ];

  options.openwrt.firewall =
    uci.sectionOptions "defaults" {
      description = "Global firewall defaults (one anonymous section)";
      options = {
        input = opt policy "Policy for the INPUT chain.";
        output = opt policy "Policy for the OUTPUT chain.";
        forward = opt policy "Policy for the FORWARD chain.";
        synflood_protect = opt types.bool "Enable SYN flood protection.";
        synflood_rate = opt types.str "SYN flood rate limit, e.g. `25/second`.";
        synflood_burst = opt types.int "SYN flood burst.";
        drop_invalid = opt types.bool "Drop invalid packets (conntrack state INVALID).";
        tcp_syncookies = opt types.bool "Enable TCP SYN cookies.";
        tcp_ecn = opt (types.ints.between 0 2) "TCP ECN: 0 off, 1 on, 2 on when requested.";
        tcp_window_scaling = opt types.bool "Enable TCP window scaling.";
        accept_redirects = opt types.bool "Accept ICMP redirects.";
        accept_source_route = opt types.bool "Accept source-routed packets.";
        flow_offloading = opt types.bool "Software flow offloading.";
        flow_offloading_hw = opt types.bool "Hardware flow offloading (needs `flow_offloading`).";
        auto_helper = opt types.bool "Attach conntrack helpers automatically.";
        auto_includes = opt types.bool "Include /usr/share/nftables.d snippets.";
        custom_chains = opt types.bool "Create user chains (fw3 only).";
        disable_ipv6 = opt types.bool "Disable IPv6 firewall rules (fw3 only).";
      };
    }
    // uci.sectionOptions "zone" {
      description = "Firewall zones";
      options = {
        name = req types.str "Zone name, referenced by `src`/`dest` (max 11 characters)." "lan";
        enabled = opt types.bool "Set to `false` to disable this zone.";
        network = opt (types.listOf types.str) "Logical interfaces (`network.interface.*`) in this zone.";
        device = opt (types.listOf types.str) "Raw devices in this zone.";
        subnet = opt (types.listOf types.str) "Subnets in this zone.";
        input = opt policy "Policy for traffic to the router.";
        output = opt policy "Policy for traffic from the router.";
        forward = opt policy "Policy for traffic forwarded within/through this zone.";
        family = opt family "Restrict to an address family.";
        masq = opt types.bool "Masquerade (NAT) IPv4 traffic leaving through this zone.";
        masq6 = opt types.bool "Masquerade IPv6 traffic.";
        masq_src = opt (types.listOf types.str) "Limit masquerading to these source subnets.";
        masq_dest = opt (types.listOf types.str) "Limit masquerading to these destination subnets.";
        masq_allow_invalid = opt types.bool "Do not drop invalid packets when masquerading.";
        mtu_fix = opt types.bool "MSS clamping for outgoing traffic.";
        log = opt types.int "Log bitmask: 1 filter, 2 mangle.";
        log_limit = opt types.str "Rate limit for logging.";
        auto_helper = opt types.bool "Attach conntrack helpers automatically.";
        helper = opt (types.listOf types.str) "Conntrack helpers.";
        extra_src = opt types.str "Extra nftables expression for source matches.";
        extra_dest = opt types.str "Extra nftables expression for destination matches.";
      };
    }
    // uci.sectionOptions "forwarding" {
      description = "Allowed forwarding between zones";
      options = {
        src = req types.str "Source zone." "lan";
        dest = req types.str "Destination zone." "wan";
        name = opt types.str "Name, shown in LuCI.";
        enabled = opt types.bool "Set to `false` to disable.";
        family = opt family "Restrict to an address family.";
      };
    }
    // uci.sectionOptions "rule" {
      description = "Traffic rules";
      options = matchOptions // {
        dest_ip = opt uci.strOrList "Destination address(es) or subnet(s); prefix `!` to negate.";
        icmp_type = opt uci.strOrList "ICMP type(s), names or `type/code`.";
        device = opt types.str "Match incoming/outgoing device (see `direction`).";
        direction = opt (types.enum [
          "in"
          "out"
        ]) "Direction for `device`.";
        target = opt (types.enum [
          "ACCEPT"
          "REJECT"
          "DROP"
          "MARK"
          "NOTRACK"
          "HELPER"
          "DSCP"
        ]) "Action for matched traffic (default `DROP`).";
        set_mark = opt types.str "Mark to set with `target = MARK`.";
        set_xmark = opt types.str "XOR mark with `target = MARK`.";
        set_dscp = opt types.str "DSCP class with `target = DSCP`.";
        set_helper = opt types.str "Helper with `target = HELPER`.";
        start_date = opt types.str "Only match from this date (`YYYY-MM-DD`).";
        stop_date = opt types.str "Only match until this date.";
        start_time = opt types.str "Only match from this time (`hh:mm:ss`).";
        stop_time = opt types.str "Only match until this time.";
        weekdays = opt types.str "Only match on these weekdays (`Mon Tue …`).";
        utc_time = opt types.bool "Interpret times as UTC.";
      };
    }
    // uci.sectionOptions "redirect" {
      description = "Port forwards (DNAT) and source NAT";
      options = matchOptions // {
        src_dip = opt types.str "Original destination address (DNAT) / new source address (SNAT).";
        src_dport = opt uci.port "Original destination port (DNAT).";
        dest_ip = opt types.str "Internal address to forward to (DNAT) / match destination (SNAT).";
        target = opt (types.enum [
          "DNAT"
          "SNAT"
        ]) "NAT type (default `DNAT`).";
        reflection = opt types.bool "NAT reflection (hairpin) for this redirect.";
        reflection_src = opt (types.enum [
          "internal"
          "external"
        ]) "Source address used for reflected traffic.";
        reflection_zone = opt (types.listOf types.str) "Zones to apply reflection to.";
        helper = opt types.str "Conntrack helper.";
      };
    };
}
