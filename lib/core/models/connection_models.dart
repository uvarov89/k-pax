import 'package:pulse_vpn/core/models/app_settings.dart';

enum VpnConnectionState {
  disconnected,
  connecting,
  connected,
  disconnecting,
  error,
}

enum AppUserMode { simple, pro }

enum LocationMode { auto, country }

enum TunnelProtocol {
  auto,
  vlessReality,
  hysteria2,
  grpc,
  tuic,
  message,
  /// Non-default — not selected unless user opts in after license/CVE OK.
  wireguard,
  amneziaWg,
}

enum BypassMode { auto, tcpOnly, udpPrefer }

extension TunnelProtocolLabel on TunnelProtocol {
  String get labelRu => switch (this) {
        TunnelProtocol.auto => 'Авто',
        TunnelProtocol.vlessReality => 'VLESS',
        TunnelProtocol.hysteria2 => 'Hysteria2',
        TunnelProtocol.grpc => 'Запасной',
        TunnelProtocol.tuic => 'TUIC',
        TunnelProtocol.message => 'Сообщения',
        TunnelProtocol.wireguard => 'WireGuard (beta)',
        TunnelProtocol.amneziaWg => 'AmneziaWG (beta)',
      };

  /// Reality/Hysteria subscription export paths must ignore these.
  bool get isExperimentalUdpTunnel =>
      this == TunnelProtocol.wireguard || this == TunnelProtocol.amneziaWg;
}

extension BypassModeLabel on BypassMode {
  String get labelRu => switch (this) {
        BypassMode.auto => 'Авто',
        BypassMode.tcpOnly => 'Только TCP',
        BypassMode.udpPrefer => 'Сначала UDP',
      };
}

class ProSettings {
  const ProSettings({
    this.protocol = TunnelProtocol.auto,
    this.bypassMode = BypassMode.auto,
    this.dnsAutomatic = true,
    // Android default on; Windows forces false in tunnel_config / settings load.
    this.killSwitch = true,
    /// Windows-only experimental WFP path — default OFF until live box confirm.
    this.windowsExperimentalWfp = false,
    // Disabled by default: IPv4-only TUN + reject IPv6 (proven Win/Android path).
    this.ipv6Mode = Ipv6Mode.disabled,
    this.protocolFallback = true,
    this.reconnectPolicy = ReconnectPolicy.normal,
    this.dnsShieldModeIndex = 0,
    this.trustedNetworkIds = const [],
    this.pauseVpnOnTrustedNetwork = false,
  });

  final TunnelProtocol protocol;
  final BypassMode bypassMode;
  final bool dnsAutomatic;
  final bool killSwitch;
  final bool windowsExperimentalWfp;
  final Ipv6Mode ipv6Mode;
  final bool protocolFallback;
  final ReconnectPolicy reconnectPolicy;
  /// Index into [DnsShieldMode] (0=off).
  final int dnsShieldModeIndex;
  final List<String> trustedNetworkIds;
  final bool pauseVpnOnTrustedNetwork;

  ProSettings copyWith({
    TunnelProtocol? protocol,
    BypassMode? bypassMode,
    bool? dnsAutomatic,
    bool? killSwitch,
    bool? windowsExperimentalWfp,
    Ipv6Mode? ipv6Mode,
    bool? protocolFallback,
    ReconnectPolicy? reconnectPolicy,
    int? dnsShieldModeIndex,
    List<String>? trustedNetworkIds,
    bool? pauseVpnOnTrustedNetwork,
  }) {
    return ProSettings(
      protocol: protocol ?? this.protocol,
      bypassMode: bypassMode ?? this.bypassMode,
      dnsAutomatic: dnsAutomatic ?? this.dnsAutomatic,
      killSwitch: killSwitch ?? this.killSwitch,
      windowsExperimentalWfp:
          windowsExperimentalWfp ?? this.windowsExperimentalWfp,
      ipv6Mode: ipv6Mode ?? this.ipv6Mode,
      protocolFallback: protocolFallback ?? this.protocolFallback,
      reconnectPolicy: reconnectPolicy ?? this.reconnectPolicy,
      dnsShieldModeIndex: dnsShieldModeIndex ?? this.dnsShieldModeIndex,
      trustedNetworkIds: trustedNetworkIds ?? this.trustedNetworkIds,
      pauseVpnOnTrustedNetwork:
          pauseVpnOnTrustedNetwork ?? this.pauseVpnOnTrustedNetwork,
    );
  }
}
