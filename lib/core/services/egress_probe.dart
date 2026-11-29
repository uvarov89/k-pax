/// Structured SoftProbe egress result + Smart Connect scoring (roadmap B1).
///
/// Parses Cloudflare `cdn-cgi/trace` bodies (`ip=` / `loc=`) and optional
/// ifconfig-style JSON. Pure helpers — networking stays in tunnel_connectivity.
class EgressProbeResult {
  const EgressProbeResult({
    required this.ok,
    this.ip,
    this.countryCode,
    this.rttMs,
    this.clashOk = false,
    this.source,
  });

  final bool ok;
  final String? ip;
  final String? countryCode;
  final int? rttMs;
  final bool clashOk;
  final String? source;

  static final _ipRe = RegExp(r'(?:^|\n)ip=([0-9a-fA-F:.]+)');
  static final _locRe = RegExp(r'(?:^|\n)loc=([A-Za-z]{2})');
  static final _v4Re = RegExp(
    r'\b((?:\d{1,3}\.){3}\d{1,3})\b',
  );

  /// Cloudflare trace text, or a body that at least contains `ip=`/`loc=`.
  factory EgressProbeResult.fromCloudflareTrace(
    String body, {
    int? rttMs,
    bool clashOk = false,
    String? source,
  }) {
    final ip = _ipRe.firstMatch(body)?.group(1);
    final loc = _locRe.firstMatch(body)?.group(1)?.toUpperCase();
    final ok = ip != null && loc != null;
    return EgressProbeResult(
      ok: ok,
      ip: ip,
      countryCode: loc,
      rttMs: rttMs,
      clashOk: clashOk,
      source: source ?? 'cloudflare-trace',
    );
  }

  /// Best-effort parse of `{"ip":"..."}` / plain IPv4 lines (ifconfig.me style).
  factory EgressProbeResult.fromIfconfigStyle(
    String body, {
    int? rttMs,
    bool clashOk = false,
    String? source,
  }) {
    final trimmed = body.trim();
    String? ip;
    if (trimmed.startsWith('{')) {
      final m = RegExp(r'"ip"\s*:\s*"([^"]+)"').firstMatch(trimmed);
      ip = m?.group(1);
    } else {
      ip = _v4Re.firstMatch(trimmed)?.group(1);
    }
    return EgressProbeResult(
      ok: ip != null,
      ip: ip,
      rttMs: rttMs,
      clashOk: clashOk,
      source: source ?? 'ifconfig-style',
    );
  }
}

/// Rank connect candidates: SoftProbe + Clash + RTT + expected exit IP/country.
class SmartConnectScorer {
  const SmartConnectScorer._();

  /// Higher is better. Inconclusive SoftProbe always scores below usable nodes.
  ///
  /// Country match alone is never enough: missing IP fails closed. When an
  /// expected country/IP is known, mismatch also fails closed (no soft penalty).
  static int score({
    required EgressProbeResult? egress,
    String? expectedCountryCode,
    String? expectedExitIp,
  }) {
    if (egress == null || !egress.ok) return -1000;
    final gotIp = (egress.ip ?? '').trim();
    if (gotIp.isEmpty) return -1000;
    var s = 100;
    if (egress.clashOk) s += 40;
    final rtt = egress.rttMs;
    if (rtt != null) {
      if (rtt <= 80) {
        s += 30;
      } else if (rtt <= 160) {
        s += 20;
      } else if (rtt <= 300) {
        s += 10;
      } else {
        s -= (rtt ~/ 100).clamp(0, 20);
      }
    }
    final wantCc = (expectedCountryCode ?? '').trim().toUpperCase();
    final gotCc = (egress.countryCode ?? '').trim().toUpperCase();
    if (wantCc.isNotEmpty && gotCc.isNotEmpty && wantCc != gotCc) {
      return -1000;
    }
    if (wantCc.isNotEmpty && gotCc.isNotEmpty && wantCc == gotCc) {
      s += 50;
    }
    final wantIp = (expectedExitIp ?? '').trim();
    if (wantIp.isNotEmpty && wantIp != gotIp) {
      return -1000;
    }
    if (wantIp.isNotEmpty && wantIp == gotIp) {
      s += 80;
    }
    return s;
  }

  /// Pick best index; returns -1 when none are usable.
  static int bestIndex(
    List<EgressProbeResult?> results, {
    List<String?>? expectedCountryCodes,
    List<String?>? expectedExitIps,
  }) {
    var bestI = -1;
    var bestS = -999999;
    for (var i = 0; i < results.length; i++) {
      final s = score(
        egress: results[i],
        expectedCountryCode: expectedCountryCodes != null &&
                i < expectedCountryCodes.length
            ? expectedCountryCodes[i]
            : null,
        expectedExitIp:
            expectedExitIps != null && i < expectedExitIps.length
                ? expectedExitIps[i]
                : null,
      );
      if (s > bestS) {
        bestS = s;
        bestI = i;
      }
    }
    return bestS <= -1000 ? -1 : bestI;
  }
}
