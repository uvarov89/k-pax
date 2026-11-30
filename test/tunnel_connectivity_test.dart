import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/services/egress_probe.dart';
import 'package:pulse_vpn/core/services/tunnel_connectivity.dart';

void main() {
  test('first successful endpoint completes the round', () async {
    final called = <String>[];
    final result = await verifyTunnelConnectivity(
      settle: Duration.zero,
      attemptsPerEndpoint: 1,
      probe: (endpoint) async {
        called.add(endpoint.host);
        if (endpoint.host != 'www.cloudflare.com') return null;
        return const EgressProbeResult(
          ok: true,
          ip: '198.51.100.1',
          countryCode: 'DE',
        );
      },
    );
    expect(called, contains('www.cloudflare.com'));
    expect(result.countryCode, 'DE');
  });

  test('succeeds only when trace returns route-bound egress proof', () async {
    final result = await verifyTunnelConnectivity(
      settle: Duration.zero,
      attemptsPerEndpoint: 1,
      probe: (endpoint) async {
        if (endpoint.host == 'www.gstatic.com') return null;
        if (endpoint.host != 'www.cloudflare.com') return null;
        return const EgressProbeResult(
          ok: true,
          ip: '198.51.100.2',
          countryCode: 'FI',
        );
      },
    );
    expect(result.ip, '198.51.100.2');
  });

  test('generate_204 without IP proof no longer marks tunnel connected', () async {
    await expectLater(
      verifyTunnelConnectivity(
      settle: Duration.zero,
      attemptsPerEndpoint: 1,
      probe: (endpoint) async {
          if (endpoint.host == 'cp.cloudflare.com') {
            return const EgressProbeResult(ok: false, source: 'generate_204');
          }
          return null;
        },
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('retries a second round after all endpoints fail once', () async {
    var rounds = 0;
    final result = await verifyTunnelConnectivity(
      settle: Duration.zero,
      attemptsPerEndpoint: 2,
      probe: (endpoint) async {
        if (endpoint.host == 'www.cloudflare.com') {
          rounds++;
          if (rounds >= 2) {
            return const EgressProbeResult(
              ok: true,
              ip: '198.51.100.3',
              countryCode: 'PL',
            );
          }
        }
        return null;
      },
    );
    expect(result.countryCode, 'PL');
    expect(rounds, greaterThanOrEqualTo(2));
  });

  test('no traffic does not produce a false connected result', () async {
    await expectLater(
      verifyTunnelConnectivity(
        settle: Duration.zero,
        attemptsPerEndpoint: 1,
        probe: (_) async => null,
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('assertClashSawProxyTraffic rejects empty secret', () async {
    await expectLater(
      assertClashSawProxyTraffic(''),
      throwsA(isA<StateError>()),
    );
  });

  test('SoftProbe timeout stays fail-fast but above high-RTT floor', () {
    // VN→EU RTT can exceed 1s; 5s burned the hang budget on dead paths.
    expect(kSoftProbeTimeout.inMilliseconds, greaterThanOrEqualTo(2000));
    expect(kSoftProbeTimeout.inMilliseconds, lessThanOrEqualTo(3000));
  });

  test('ViaProxy keeps caller SoftProbe when Clash API is unreachable', () async {
    // Mirrors Android: Clash netns isolation must not discard IP SoftProbe.
    final result = await verifyTunnelConnectivityViaProxy(
      clashSecret: 'unit-test-secret',
      clashProofAttempts: 1,
      probe: (_) async => const EgressProbeResult(
        ok: true,
        ip: '203.0.113.10',
        countryCode: 'DE',
        source: 'unit',
      ),
    );
    expect(result.ip, '203.0.113.10');
    expect(result.clashOk, isFalse);
  });

  test('ViaProxy default does not require mixed proxy SoftProbe', () async {
    // Regression guard: forcing 127.0.0.1:2080 broke Android UI→VPN netns.
    var probes = 0;
    final result = await verifyTunnelConnectivityViaProxy(
      clashSecret: 'unit-test-secret',
      clashProofAttempts: 1,
      requireLocalMixedProxy: false,
      probe: (_) async {
        probes++;
        return const EgressProbeResult(
          ok: true,
          ip: '203.0.113.11',
          countryCode: 'FI',
        );
      },
    );
    expect(probes, greaterThan(0));
    expect(result.ip, '203.0.113.11');
  });
}
