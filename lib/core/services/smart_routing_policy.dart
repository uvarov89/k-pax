import 'package:pulse_vpn/core/models/app_settings.dart';
import 'package:pulse_vpn/core/models/connection_models.dart';
import 'package:pulse_vpn/core/models/split_tunnel.dart';

/// Honest Smart Routing contract (roadmap P1.4).
///
/// Documents what the tunnel JSON actually does today so UI/docs cannot claim
/// unsupported IPv6 pass-through or silent clearnet DNS.
class SmartRoutingPolicy {
  const SmartRoutingPolicy._();

  /// TUN is IPv4-only; IPv6 is rejected in route rules (1.0.50 semantics).
  /// Enabling [Ipv6Mode.enabled] only changes DNS strategy — it does not
  /// provide working IPv6 inside the tunnel.
  static bool ipv6PassThroughSupported(Ipv6Mode mode) {
    // Explicit: no mode currently delivers IPv6 through the TUN.
    return false;
  }

  static bool mustRejectIpv6InRouteRules(Ipv6Mode mode) => true;

  /// DNS queries are hijacked into sing-box; remote DNS detours via proxy when
  /// dnsAutomatic is on. There is no silent clearnet stub resolver.
  static bool dnsHijackRequired(ProSettings settings) => true;

  /// Split-tunnel process rules are Windows-oriented; Android uses per-app
  /// proxy APIs. Callers must not claim full parity across platforms.
  static bool windowsProcessSplitSupported(AppSettings? app) {
    if (app == null) return false;
    return app.splitTunnelMode != SplitTunnelMode.allApps &&
        app.splitTunnelPackages.isNotEmpty;
  }

  /// Human-readable limitation for settings/help surfaces.
  static String ipv6LimitationSummary(Ipv6Mode mode) {
    if (mode == Ipv6Mode.enabled) {
      return 'IPv6 mode only adjusts DNS preference; the tunnel still rejects '
          'IPv6 traffic (IPv4-only TUN). Full IPv6 pass-through is not supported.';
    }
    return 'IPv6 is blocked by the tunnel (IPv4-only).';
  }
}
