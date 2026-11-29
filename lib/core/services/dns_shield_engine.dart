import 'package:pulse_vpn/core/security/dns_shield_policy.dart';

/// Applies DNS Shield lists to sing-box DNS/route snippets (roadmap B4).
///
/// Bundled lists are coarse tracker/malware suffixes — no browse-history
/// logging. Trusted networks skip shield entirely via [DnsShieldPolicy].
class DnsShieldEngine {
  const DnsShieldEngine({
    required this.policy,
    this.standardSuffixes = const [],
    this.strictSuffixes = const [],
  });

  final DnsShieldPolicy policy;
  final List<String> standardSuffixes;
  final List<String> strictSuffixes;

  List<String> activeSuffixes({String? networkId}) {
    if (!policy.appliesOnNetwork(networkId)) return const [];
    switch (policy.mode) {
      case DnsShieldMode.off:
        return const [];
      case DnsShieldMode.standard:
        return _normalize(standardSuffixes);
      case DnsShieldMode.strict:
        return _normalize([...standardSuffixes, ...strictSuffixes]);
    }
  }

  /// Route rules that reject shielded domains (action: reject).
  List<Map<String, Object?>> routeRejectRules({String? networkId}) {
    final suffixes = activeSuffixes(networkId: networkId);
    if (suffixes.isEmpty) return const [];
    return [
      {
        'domain_suffix': suffixes,
        'action': 'reject',
      },
    ];
  }

  /// Whether VPN may pause on a trusted network (settings opt-in).
  bool shouldPauseVpnOnTrustedNetwork({
    required String? networkId,
    required bool pauseVpnOnTrusted,
  }) {
    if (!pauseVpnOnTrusted) return false;
    final id = (networkId ?? '').trim();
    if (id.isEmpty) return false;
    return policy.trustedNetworkIds.contains(id);
  }

  static List<String> _normalize(List<String> raw) {
    final out = <String>{};
    for (final line in raw) {
      var s = line.trim().toLowerCase();
      if (s.isEmpty || s.startsWith('#')) continue;
      if (s.startsWith('.')) s = s.substring(1);
      if (s.isEmpty || s.contains(' ') || s.contains('/')) continue;
      out.add(s);
    }
    return out.toList()..sort();
  }

  /// Parse a bundled list file body.
  static List<String> parseListBody(String body) =>
      _normalize(body.split(RegExp(r'\r?\n')));
}
