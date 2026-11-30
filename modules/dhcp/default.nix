# dnsmasq / odhcpd, see https://openwrt.org/docs/guide-user/base-system/dhcp
# Only the common dnsmasq options are typed; the rest pass through untyped.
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

  serverMode = types.enum [
    "server"
    "relay"
    "hybrid"
    "disabled"
  ];
in
{
  imports = [ { options.openwrt.dhcp = uci.freeformConfig; } ];

  options.openwrt.dhcp =
    uci.sectionOptions "dnsmasq" {
      description = "dnsmasq instances (DNS + DHCP)";
      options = {
        domain = opt types.str "Local domain.";
        local = opt types.str "Domain(s) answered only locally, e.g. `/lan/`.";
        domainneeded = opt types.bool "Never forward plain names (without dots).";
        boguspriv = opt types.bool "Do not forward reverse lookups for private ranges.";
        filterwin2k = opt types.bool "Filter useless Windows-originated DNS queries.";
        localise_queries = opt types.bool "Answer with the address of the interface the query came in on.";
        rebind_protection = opt types.bool "Discard upstream answers containing private addresses.";
        rebind_localhost = opt types.bool "Allow 127.0.0.0/8 answers (for RBL services).";
        rebind_domain = opt (types.listOf types.str) "Domains allowed to resolve to private addresses.";
        expandhosts = opt types.bool "Add the local domain to plain names from /etc/hosts.";
        authoritative = opt types.bool "Be the only DHCP server on the network.";
        readethers = opt types.bool "Read static leases from /etc/ethers.";
        leasefile = opt types.str "Lease file.";
        resolvfile = opt types.str "Upstream resolvers file.";
        noresolv = opt types.bool "Ignore `resolvfile`; use only `server`.";
        server = opt (types.listOf types.str) "Upstream DNS servers (`/domain/addr` form allowed).";
        address = opt (types.listOf types.str) "Static answers, `/domain/addr`.";
        ipset = opt (types.listOf types.str) "Fill ipsets from resolved names, `/domain/set`.";
        interface = opt (types.listOf types.str) "Listen only on these interfaces.";
        notinterface = opt (types.listOf types.str) "Never listen on these interfaces.";
        nonwildcard = opt types.bool "Bind only to configured interfaces.";
        localservice = opt types.bool "Answer only clients on local subnets.";
        port = opt types.port "DNS port (0 disables DNS).";
        cachesize = opt types.int "DNS cache size.";
        ednspacket_max = opt types.int "Maximum EDNS0 UDP packet size.";
        sequential_ip = opt types.bool "Allocate addresses sequentially.";
        logqueries = opt types.bool "Log DNS queries.";
        dnsforwardmax = opt types.int "Maximum concurrent forwarded queries.";
      };
    }
    // uci.sectionOptions "dhcp" {
      description = "DHCP / RA settings per interface";
      options = {
        interface = mkOption {
          type = types.str;
          example = "lan";
          description = "Logical interface (`network.interface.*`) this pool belongs to.";
        };
        ignore = opt types.bool "Do not serve DHCP on this interface.";
        start = opt types.int "Offset of the first leased address from the network address.";
        limit = opt types.int "Number of leasable addresses.";
        leasetime = opt types.str "Lease time, e.g. `12h`.";
        dynamicdhcp = opt types.bool "Lease to unknown clients (`false`: static leases only).";
        force = opt types.bool "Serve DHCP even if another server is detected.";
        netmask = opt types.str "Override the netmask handed out.";
        dhcp_option = opt (types.listOf types.str) "Extra DHCP options, e.g. `6,192.168.1.3`.";
        dhcpv4 = opt (types.enum [
          "server"
          "disabled"
        ]) "odhcpd DHCPv4 mode.";
        dhcpv6 = opt serverMode "odhcpd DHCPv6 mode.";
        ra = opt serverMode "odhcpd router advertisement mode.";
        ra_flags = opt (types.listOf types.str) "RA flags: `managed-config`, `other-config`, `home-agent`, `none`.";
        ndp = opt serverMode "odhcpd NDP proxy mode.";
        dns_service = opt types.bool "Announce the router as DNS server via DHCPv6/RA.";
        master = opt types.bool "Master interface for relaying.";
      };
    }
    // uci.sectionOptions "host" {
      description = "Static DHCP leases";
      options = {
        name = opt types.str "Hostname.";
        mac = opt uci.strOrList "MAC address(es).";
        ip = opt types.str "IPv4 address (`ignore` to refuse service).";
        hostid = opt types.str "IPv6 interface identifier (hex).";
        duid = opt types.str "DHCPv6 DUID.";
        leasetime = opt types.str "Lease time for this host.";
        dns = opt types.bool "Add a DNS entry for `name`.";
        tag = opt uci.strOrList "dnsmasq tag(s) to set.";
        broadcast = opt types.bool "Force broadcast replies.";
        instance = opt types.str "dnsmasq instance this lease belongs to.";
      };
    }
    // uci.sectionOptions "domain" {
      description = "Static DNS A/AAAA records";
      options = {
        name = opt types.str "Hostname.";
        ip = opt types.str "Address.";
      };
    }
    // uci.sectionOptions "odhcpd" {
      description = "odhcpd settings (one named section `odhcpd`)";
      options = {
        maindhcp = opt types.bool "Let odhcpd also serve DHCPv4 (instead of dnsmasq).";
        leasefile = opt types.str "Lease file.";
        leasetrigger = opt types.str "Script run when leases change.";
        loglevel = opt (types.ints.between 0 7) "Syslog level.";
      };
    };
}
