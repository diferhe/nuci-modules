# Wireless (mac80211 + hostapd), see https://openwrt.org/docs/guide-user/network/wifi/basic
#
# Two MLO (Wi-Fi 7 multi-link) schemes exist:
#
# - MediaTek SDK builds (e.g. BPI-R4 with BE14): a named `wifi-mld` section
#   holds the MLD-wide settings (SSID, key, encryption); each member link is a
#   `wifi-iface` on one radio with the same `mld_id`. The driver script copies
#   every `wifi-mld` option onto its members.
# - Upstream OpenWrt: one `wifi-iface` with `mlo = true` and `device` listing
#   the radios.
#
# Option lists follow mac80211.sh / hostapd.sh / netifd-wireless.sh; anything
# not typed here still passes through untyped.
{ lib, config, ... }:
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

  flag = types.either types.bool types.int; # declared as int in the scripts, used as 0/1
  mldId = types.ints.between 1 16;

  htmode = types.strMatching "NOHT|HT(20|40[+-]?)|VHT(20|40|80|160)|HE(20|40|80|160)|EHT(20|40|80|160|320)";

  encryptionDoc = ''
    Encryption: `none`, `owe`, `psk2`, `psk-mixed`, `sae`, `sae-mixed`,
    `sae-ext`, `psk-sae`, `wpa2`, `wpa3`, … optionally with a cipher suffix
    (`+ccmp`, `+gcmp256`, …).'';

  # security options shared by wifi-iface and wifi-mld
  securityOptions = {
    ssid = opt types.str "Network name.";
    encryption = opt types.str encryptionDoc;
    key = opt types.str "Pre-shared key / SAE password (use a `@secret@` placeholder).";
    encryption_rsno = opt types.str "MediaTek: RSN override encryption (e.g. `sae`), advertised next to `encryption`.";
    encryption_rsno_2 = opt types.str "MediaTek: second RSN override encryption (e.g. `sae-ext`).";
    ieee80211w = opt (types.ints.between 0 2) "Management frame protection: 0 off, 1 optional, 2 required.";
    sae_pwe = opt (types.ints.between 0 2) "SAE password element: 0 hunting-and-pecking, 1 hash-to-element, 2 both.";
    sae_groups = opt (types.listOf types.str) "Allowed SAE groups.";
  };

  wireless = config.openwrt.wireless;
  ifaces = lib.attrValues wireless.wifi-iface ++ wireless."@wifi-iface";
  mlds = lib.attrValues wireless.wifi-mld;
  enabled = s: s.disabled != true;
  mldMembers = id: lib.filter (i: i.mld_id == id && enabled i) ifaces;
  usedMldIds = lib.unique (lib.filter (id: id != null) (map (i: i.mld_id) ifaces));
  mldIds = map (m: m.mld_id) mlds;
  radioOf = dev: wireless.wifi-device.${dev} or null;
in
{
  imports = [ { options.openwrt.wireless = uci.freeformConfig; } ];

  options.openwrt.wireless =
    uci.sectionOptions "wifi-device" {
      description = "Radios";
      options = {
        type = opt types.str "Driver, `mac80211`.";
        path = opt types.str "Device path of the radio (from `wifi config`).";
        phy = opt types.str "phy name, alternative to `path`.";
        macaddr = opt types.str "MAC address of the radio.";
        radio = opt types.int "Radio index on multi-radio devices.";
        disabled = opt types.bool "Disable the radio.";
        band = opt (types.enum [
          "2g"
          "5g"
          "6g"
          "60g"
        ]) "Frequency band.";
        channel = opt (types.either types.ints.positive (
          types.enum [ "auto" ]
        )) "Channel number or `auto`.";
        channels = opt (types.listOf types.str) "Channels for automatic selection.";
        htmode = opt htmode "Channel width / standard: `HT20`, `VHT80`, `HE160`, `EHT320`, … (`EHT*` required for MLO links).";
        country = opt types.str "Two-letter country code (regulatory domain).";
        txpower = opt types.int "Transmit power in dBm.";
        noscan = opt types.bool "Skip the overlapping BSS scan (force 40 MHz+).";
        legacy_rates = opt types.bool "Allow 802.11b rates.";
        cell_density = opt (types.ints.between 0 3) "Raise minimum rates for dense deployments (0 off … 3 very high).";
        beacon_int = opt types.int "Beacon interval in TU.";
        distance = opt types.str "Distance to the farthest client in meters (or `auto`).";
        rnr = opt flag "Reduced neighbor report (advertise co-located APs).";
        mbssid = opt flag "Multiple BSSID beacons (6 GHz).";
        background_radar = opt types.bool "Background radar detection (DFS) on a separate chain.";
        acs_exclude_dfs = opt types.bool "Exclude DFS channels from automatic selection.";
        he_bss_color = opt (types.ints.between 1 63) "HE BSS color.";
        tx_burst = opt types.str "MediaTek: TX burst (`0.0` disables).";
        sku_idx = opt types.int "MediaTek: power table (SKU) index.";
        hostapd_options = opt (types.listOf types.str) "Raw hostapd lines for this radio.";
      };
    }
    // uci.sectionOptions "wifi-iface" {
      description = "Wireless networks (BSS) and stations";
      options = securityOptions // {
        device = opt uci.strOrList "Radio (`wifi-device` name); several radios with `mlo = true` on upstream OpenWrt.";
        network = opt uci.strOrList "Logical interface(s) (`network.interface.*`) to attach to.";
        mode = opt (types.enum [
          "ap"
          "sta"
          "adhoc"
          "wds"
          "monitor"
          "mesh"
        ]) "Operating mode.";
        disabled = opt types.bool "Disable this network.";
        ifname = opt types.str "Interface name.";
        macaddr = opt types.str "BSSID / MAC address override (`random` allowed).";
        hidden = opt types.bool "Do not broadcast the SSID.";
        isolate = opt types.bool "Isolate clients from each other.";
        wmm = opt types.bool "WMM (QoS); required for 802.11n and later.";
        maxassoc = opt types.int "Maximum number of clients.";
        macfilter = opt (types.enum [
          "disable"
          "allow"
          "deny"
        ]) "MAC filter policy for `maclist`.";
        maclist = opt (types.listOf types.str) "MAC addresses for `macfilter`.";
        ieee80211r = opt types.bool "Fast BSS transition (802.11r).";
        mobility_domain = opt types.str "802.11r mobility domain (4 hex digits).";
        ft_over_ds = opt types.bool "802.11r over the distribution system.";
        ft_psk_generate_local = opt types.bool "Generate 802.11r keys locally for PSK.";
        ieee80211k = opt types.bool "Radio resource management (802.11k).";
        bss_transition = opt types.bool "BSS transition management (802.11v).";
        mbo = opt types.bool "Multi-band operation (Wi-Fi Agile Multiband).";
        rnr = opt types.bool "Reduced neighbor report for this BSS.";
        beacon_prot = opt types.bool "Beacon protection.";
        ocv = opt (types.ints.between 0 2) "Operating channel validation.";
        dtim_period = opt types.int "DTIM period.";
        disassoc_low_ack = opt types.bool "Disconnect clients with poor acknowledgement.";
        multicast_to_unicast_all = opt types.bool "Convert multicast to unicast for all clients.";
        wds = opt types.bool "4-address (WDS) mode.";
        start_disabled = opt flag "Start with beaconing disabled.";
        assocresp_elements = opt types.str "Extra association response elements (hex).";
        vendor_elements = opt types.str "Extra beacon vendor elements (hex).";
        hostapd_bss_options = opt (types.listOf types.str) "Raw hostapd lines for this BSS.";
        mlo = opt types.bool "Upstream OpenWrt: multi-link operation over all radios in `device`.";
        mld_id = opt mldId "MediaTek: member of the `wifi-mld` section with this `mld_id`.";
        mld_link_id = opt types.int "MediaTek: fixed link ID within the MLD.";
        mld_primary = opt types.bool "MediaTek: primary link of the MLD.";
        mld_single_link = opt types.bool "MediaTek: single-link MLD.";
        mld_allowed_phy_bitmap = opt types.int "MediaTek: bitmap of radios allowed as links.";
      };
    }
    // uci.sectionOptions "wifi-mld" {
      description = "MediaTek SDK: multi-link device (Wi-Fi 7 MLO); must be named";
      options = securityOptions // {
        mld_id = mkOption {
          type = mldId;
          example = 1;
          description = "ID referenced by the member `wifi-iface` sections (1–16).";
        };
        mld_addr = opt types.str "MLD MAC address (generated from the radio address when unset).";
        ifname = opt types.str "Interface name of the MLD.";
      };
    };

  config.openwrtAssertions = [
    {
      assertion = wireless."@wifi-mld" == [ ];
      message = ''openwrt.wireless."@wifi-mld": wifi-mld sections must be named (wifi-mld.<name>); the driver ignores anonymous ones.'';
    }
    {
      assertion = lib.length mldIds == lib.length (lib.unique mldIds);
      message = "openwrt.wireless.wifi-mld: mld_id values must be unique, got ${toString mldIds}.";
    }
  ]
  ++ map (id: {
    assertion = lib.elem id mldIds;
    message = "openwrt.wireless: wifi-iface sections use mld_id ${toString id}, but no wifi-mld section has it.";
  }) usedMldIds
  ++ map (id: {
    assertion = lib.length (mldMembers id) <= 3;
    message = "openwrt.wireless: MLD ${toString id} has ${toString (lib.length (mldMembers id))} enabled links, at most 3 are supported.";
  }) usedMldIds
  ++ lib.concatMap (
    i:
    let
      radio = if lib.isString i.device then radioOf i.device else null;
    in
    lib.optional (i.mld_id != null && radio != null && radio.htmode != null) {
      assertion = lib.hasPrefix "EHT" radio.htmode;
      message = "openwrt.wireless: radio ${i.device} carries an MLD link (mld_id ${toString i.mld_id}) but has htmode ${radio.htmode}; MLO needs an EHT* htmode.";
    }
  ) ifaces
  ++ lib.concatLists (
    lib.mapAttrsToList (
      name: m:
      lib.mapAttrsToList (o: v: {
        assertion = !(lib.isString v && builtins.match ".*[[:space:]].*" v != null);
        message = "openwrt.wireless.wifi-mld.${name}.${o}: the driver splits wifi-mld options on whitespace, so values cannot contain spaces.";
      }) (lib.filterAttrs (_: v: v != null) m)
    ) wireless.wifi-mld
  );
}
