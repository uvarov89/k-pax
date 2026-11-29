import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/services/egress_probe.dart';

void main() {
  test('parses cloudflare trace ip/loc', () {
    const body = 'fl=1\nip=203.0.113.9\nloc=DE\n';
    final r = EgressProbeResult.fromCloudflareTrace(body, rttMs: 40);
    expect(r.ok, isTrue);
    expect(r.ip, '203.0.113.9');
    expect(r.countryCode, 'DE');
  });

  test('parses ifconfig-style JSON and plain IP', () {
    final j = EgressProbeResult.fromIfconfigStyle('{"ip":"198.51.100.1"}');
    expect(j.ok, isTrue);
    expect(j.ip, '198.51.100.1');
    final p = EgressProbeResult.fromIfconfigStyle('198.51.100.2\n');
    expect(p.ip, '198.51.100.2');
  });

  test('SmartConnectScorer prefers clash + country match + low RTT', () {
    final good = EgressProbeResult(
      ok: true,
      ip: '203.0.113.1',
      countryCode: 'FI',
      rttMs: 50,
      clashOk: true,
    );
    final bad = EgressProbeResult(
      ok: true,
      ip: '203.0.113.2',
      countryCode: 'US',
      rttMs: 400,
      clashOk: false,
    );
    expect(
      SmartConnectScorer.score(egress: good, expectedCountryCode: 'fi'),
      greaterThan(
        SmartConnectScorer.score(egress: bad, expectedCountryCode: 'fi'),
      ),
    );
    expect(SmartConnectScorer.score(egress: null), lessThan(-500));
    expect(
      SmartConnectScorer.bestIndex([bad, good], expectedCountryCodes: ['FI', 'FI']),
      1,
    );
  });
}
