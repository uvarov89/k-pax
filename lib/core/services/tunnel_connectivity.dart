import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:pulse_vpn/core/services/egress_probe.dart';
import 'package:pulse_vpn/core/services/tunnel_config.dart';

typedef TunnelProbe = Future<EgressProbeResult?> Function(Uri endpoint);

/// Light post-connect check. 1.0.50 had none (Started == Connected).
/// Endpoints race in parallel (first success wins) so a blocked gstatic in RU
/// does not burn the hang budget before Cloudflare answers.
/// Settle must cover Android TUN/DNS lag after VPNStatus.STARTED — 300ms/1
/// attempt produced false [probe_fail] while panel TCP autotest stayed ok.
/// Two-hop RU front→EU needs extra settle (MSC field 2026-11-26); keep
/// fail-fast in probe timeouts, not by cutting settle below ~1.2s.
/// Pair with [assertClashSawProxyTraffic] so a clearnet leak cannot mark
/// Connected while TUN blackholes the rest of the device.
Future<EgressProbeResult> verifyTunnelConnectivity({
  TunnelProbe? probe,
  Duration settle = const Duration(milliseconds: 1300),
  int attemptsPerEndpoint = 2,
}) async {
  final test = probe ?? _probeHttps;
  // Prefer endpoints that return a concrete egress IP. Race them in parallel so
  // a slow first hop does not serialize the whole SoftProbe budget. generate_204
  // alone never proves VPN path — keep only as a warm-up, not a success signal.
  final endpoints = <Uri>[
    Uri.parse('https://www.cloudflare.com/cdn-cgi/trace'),
    Uri.parse('https://1.1.1.1/cdn-cgi/trace'),
    Uri.parse('https://ifconfig.me/ip'),
  ];
  if (settle > Duration.zero) {
    await Future<void>.delayed(settle);
  }
  // Warm TUN/DNS on slow two-hop paths without treating captive/204 as success.
  unawaited(_warmGenerate204());
  final failures = <String>[];
  for (var attempt = 0; attempt < attemptsPerEndpoint; attempt++) {
    final round = await _raceProbes(endpoints, test);
    if (round.egress != null &&
        round.egress!.ok &&
        (round.egress!.ip ?? '').trim().isNotEmpty) {
      return round.egress!;
    }
    failures
      ..clear()
      ..addAll(round.failures);
    if (attempt + 1 < attemptsPerEndpoint) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }
  throw StateError(
    'VPN-движок запущен, но доступ к интернету не подтверждён: '
    '${failures.join('; ')}',
  );
}

Future<void> _warmGenerate204() async {
  final client = HttpClient()
    ..connectionTimeout = const Duration(milliseconds: 1500)
    ..idleTimeout = const Duration(milliseconds: 1500);
  try {
    final request = await client
        .getUrl(Uri.parse('https://cp.cloudflare.com/generate_204'))
        .timeout(const Duration(milliseconds: 1500));
    final response =
        await request.close().timeout(const Duration(milliseconds: 1500));
    await response.drain<void>().timeout(const Duration(milliseconds: 1500));
  } catch (_) {
    // Warm-up only — never gates Connected.
  } finally {
    client.close(force: true);
  }
}

class _ProbeRound {
  const _ProbeRound({required this.egress, required this.failures});
  final EgressProbeResult? egress;
  final List<String> failures;
}

/// First successful probe completes the round; others are cancelled by ignoring
/// late results. All must fail before the round is considered failed.
Future<_ProbeRound> _raceProbes(
  List<Uri> endpoints,
  TunnelProbe test,
) async {
  final done = Completer<_ProbeRound>();
  var remaining = endpoints.length;
  final failures = <String>[];

  for (final endpoint in endpoints) {
    unawaited(() async {
      try {
        final result = await test(endpoint);
        if (result != null && result.ok) {
          if (!done.isCompleted) {
            done.complete(_ProbeRound(egress: result, failures: const []));
          }
          return;
        }
        failures.add('${endpoint.host}: no route-bound egress proof');
      } catch (error) {
        failures.add('${endpoint.host}: ${error.runtimeType}');
      } finally {
        remaining--;
        if (remaining == 0 && !done.isCompleted) {
          done.complete(
            _ProbeRound(egress: null, failures: List<String>.from(failures)),
          );
        }
      }
    }());
  }

  return done.future;
}

/// SoftProbe (egress IP) then Clash counters.
///
/// Default SoftProbe uses the system/TUN path (1.0.84 semantics). Forcing
/// every probe through `127.0.0.1:[kSoftProbeProxyPort]` broke Android connect:
/// the mixed inbound lives in the VPN process netns, so the UI process cannot
/// reach it (same isolation that already makes Clash API optional on Android).
///
/// Set [requireLocalMixedProxy] when Windows WFP kill-switch is armed — the UI
/// then has no clearnet permit and must exit via loopback mixed → sing-box.
/// If Clash API is unreachable, IP-bound SoftProbe still gates Connected.
Future<EgressProbeResult> verifyTunnelConnectivityViaProxy({
  required String clashSecret,
  TunnelProbe? probe,
  int clashProofAttempts = 3,
  bool requireLocalMixedProxy = false,
}) async {
  final egress = await verifyTunnelConnectivity(
    probe: probe ??
        (requireLocalMixedProxy ? _probeHttpsViaLocalMixedProxy : null),
  );
  Object? lastError;
  for (var attempt = 0; attempt < clashProofAttempts; attempt++) {
    await Future<void>.delayed(
      Duration(milliseconds: attempt == 0 ? 300 : 500),
    );
    try {
      await assertClashSawProxyTraffic(
        clashSecret,
        timeout: const Duration(seconds: 2),
      );
      return EgressProbeResult(
        ok: egress.ok,
        ip: egress.ip,
        countryCode: egress.countryCode,
        rttMs: egress.rttMs,
        clashOk: true,
        source: egress.source,
      );
    } on StateError catch (error) {
      final message = error.message;
      if (message.contains('Clash API недоступен') ||
          message.contains('Clash secret отсутствует')) {
        // SoftProbe IP proof already accepted; Clash unreachable = best-effort.
        return egress;
      }
      lastError = error;
    }
  }
  if (lastError != null) throw lastError;
  return egress;
}

/// Optional Clash proof for diagnostics / Windows traffic UI — not a connect gate.
Future<void> assertClashSawProxyTraffic(
  String secret, {
  int port = kClashPort,
  Duration timeout = const Duration(seconds: 2),
}) async {
  if (secret.isEmpty) {
    throw StateError(
      'Туннель поднят, но Clash secret отсутствует — proxy не проверен',
    );
  }
  final client = HttpClient()
    ..connectionTimeout = timeout
    ..idleTimeout = timeout;
  try {
    final request = await client
        .getUrl(Uri.parse('http://127.0.0.1:$port/connections'))
        .timeout(timeout);
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $secret');
    final response = await request.close().timeout(timeout);
    final body = await response.transform(utf8.decoder).join().timeout(timeout);
    if (response.statusCode != HttpStatus.ok) {
      throw StateError(
        'Clash API недоступен (${response.statusCode}) — proxy не проверен',
      );
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map) {
      throw StateError('Clash /connections: неожиданный ответ');
    }
    final downloadTotal = (decoded['downloadTotal'] as num?)?.toInt() ?? 0;
    final uploadTotal = (decoded['uploadTotal'] as num?)?.toInt() ?? 0;
    final connections = decoded['connections'];
    final hasConn = connections is List && connections.isNotEmpty;
    if (downloadTotal > 0 || uploadTotal > 0 || hasConn) return;
    throw StateError(
      'Туннель поднят, но трафик через proxy не зафиксирован (проверьте узел)',
    );
  } on StateError {
    rethrow;
  } catch (error) {
    throw StateError(
      'Clash API недоступен (${error.runtimeType}) — proxy не проверен',
    );
  } finally {
    client.close(force: true);
  }
}

bool _isGenerate204(Uri endpoint) {
  final path = endpoint.path;
  return path.endsWith('/generate_204') || path.endsWith('/gen_204');
}

/// Per-endpoint SoftProbe budget. Race of 3 means wall-clock ≈ this timeout on
/// full fail (not 3×). Two-hop front→relay→EU from RF often needs ~3s; dead
/// :443 still fails fast enough to hop.
const Duration kSoftProbeTimeout = Duration(milliseconds: 3000);

Future<EgressProbeResult?> _probeHttps(
  Uri endpoint, {
  bool viaLocalMixedProxy = false,
}) async {
  final client = HttpClient()
    ..connectionTimeout = kSoftProbeTimeout
    ..idleTimeout = kSoftProbeTimeout;
  if (viaLocalMixedProxy) {
    client.findProxy = (_) => 'PROXY 127.0.0.1:$kSoftProbeProxyPort';
  }
  try {
    final request = await client.getUrl(endpoint).timeout(kSoftProbeTimeout);
    request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
    final response = await request.close().timeout(kSoftProbeTimeout);
    if (_isGenerate204(endpoint)) {
      await response.drain<void>().timeout(kSoftProbeTimeout);
      // 204/200 alone do not prove that traffic used the intended tunnel.
      return null;
    }
    if (response.statusCode != HttpStatus.ok) {
      await response.drain<void>().timeout(kSoftProbeTimeout);
      return null;
    }
    final body = await response.transform(utf8.decoder).join().timeout(
      kSoftProbeTimeout,
    );
    if (body.contains('ip=') && body.contains('loc=')) {
      final parsed = EgressProbeResult.fromCloudflareTrace(
        body,
        source: viaLocalMixedProxy
            ? 'mixed:${endpoint.host}'
            : endpoint.host,
      );
      if (parsed.ok && (parsed.ip ?? '').trim().isNotEmpty) return parsed;
      return null;
    }
    // Plain-IP endpoints (ifconfig.me/ip) still prove an egress address.
    if (endpoint.path == '/ip' || endpoint.host.contains('ifconfig')) {
      final parsed = EgressProbeResult.fromIfconfigStyle(
        body,
        source: viaLocalMixedProxy
            ? 'mixed:${endpoint.host}'
            : endpoint.host,
      );
      if (parsed.ok && (parsed.ip ?? '').trim().isNotEmpty) return parsed;
    }
    return null;
  } finally {
    client.close(force: true);
  }
}

Future<EgressProbeResult?> _probeHttpsViaLocalMixedProxy(Uri endpoint) {
  return _probeHttps(endpoint, viaLocalMixedProxy: true);
}
