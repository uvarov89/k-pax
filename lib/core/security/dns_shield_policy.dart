/// DNS Shield policy (roadmap P3.2) — opt-in, privacy-preserving controls.
///
/// Default off. Trusted networks (e.g. user-marked home Wi‑Fi) skip shield.
/// This module does not log queried names; callers must not attach browse history.
enum DnsShieldMode {
  /// Feature disabled — tunnel DNS hijack alone (existing SoftProbe path).
  off,

  /// Block known malicious / tracker categories when lists are configured.
  standard,

  /// Stricter lists; still no custom crypto — uses configured resolvers only.
  strict,
}

class DnsShieldPolicy {
  const DnsShieldPolicy({
    this.mode = DnsShieldMode.off,
    this.trustedNetworkIds = const {},
  });

  final DnsShieldMode mode;
  final Set<String> trustedNetworkIds;

  bool get isEnabled => mode != DnsShieldMode.off;

  /// Shield applies only when opted in and the current network is not trusted.
  bool appliesOnNetwork(String? networkId) {
    if (!isEnabled) return false;
    final id = (networkId ?? '').trim();
    if (id.isNotEmpty && trustedNetworkIds.contains(id)) return false;
    return true;
  }

  DnsShieldPolicy copyWith({
    DnsShieldMode? mode,
    Set<String>? trustedNetworkIds,
  }) {
    return DnsShieldPolicy(
      mode: mode ?? this.mode,
      trustedNetworkIds: trustedNetworkIds ?? this.trustedNetworkIds,
    );
  }

  static String modeLabel(DnsShieldMode mode) {
    switch (mode) {
      case DnsShieldMode.off:
        return 'Off';
      case DnsShieldMode.standard:
        return 'Standard';
      case DnsShieldMode.strict:
        return 'Strict';
    }
  }
}
