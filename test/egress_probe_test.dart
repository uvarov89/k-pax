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
    final slower = EgressProbeResult(
      ok: true,
      ip: '203.0.113.2',
      countryCode: 'FI',
      rttMs: 400,
      clashOk: false,
    );
    expect(
      SmartConnectScorer.score(egress: good, expectedCountryCode: 'fi'),
      greaterThan(
        SmartConnectScorer.score(egress: slower, expectedCountryCode: 'fi'),
      ),
    );
    expect(SmartConnectScorer.score(egress: null), lessThan(-500));
    expect(
      SmartConnectScorer.bestIndex(
        [slower, good],
        expectedCountryCodes: ['FI', 'FI'],
      ),
      1,
    );
  });

  test('SmartConnectScorer: country mismatch soft; empty IP / wrong IP hard', () {
    final wrongCc = EgressProbeResult(
      ok: true,
      ip: '203.0.113.9',
      countryCode: 'US',
    );
    final noIp = EgressProbeResult(
      ok: true,
      countryCode: 'FI',
    );
    final matched = EgressProbeResult(
      ok: true,
      ip: '203.0.113.9',
      countryCode: 'FI',
    );
    // CF loc mismatch must not refuse Connected when IP proof exists.
    final mismatch = SmartConnectScorer.score(
      egress: wrongCc,
      expectedCountryCode: 'fi',
    );
    expect(mismatch, greaterThan(-1000));
    expect(mismatch, lessThan(
      SmartConnectScorer.score(egress: matched, expectedCountryCode: 'fi'),
    ));
    expect(
      SmartConnectScorer.score(egress: noIp, expectedCountryCode: 'fi'),
      lessThanOrEqualTo(-1000),
    );
    expect(
      SmartConnectScorer.score(
        egress: wrongCc,
        expectedExitIp: '198.51.100.1',
      ),
      lessThanOrEqualTo(-1000),
    );
  });
}
