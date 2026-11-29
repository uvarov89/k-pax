import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/security/dns_shield_policy.dart';

void main() {
  test('default is off and does not apply', () {
    const p = DnsShieldPolicy();
    expect(p.isEnabled, isFalse);
    expect(p.appliesOnNetwork('wifi-home'), isFalse);
  });

  test('opt-in applies except on trusted networks', () {
    final p = const DnsShieldPolicy(
      mode: DnsShieldMode.standard,
      trustedNetworkIds: {'wifi-home'},
    );
    expect(p.isEnabled, isTrue);
    expect(p.appliesOnNetwork('wifi-home'), isFalse);
    expect(p.appliesOnNetwork('wifi-cafe'), isTrue);
    expect(p.appliesOnNetwork(null), isTrue);
  });

  test('strict remains opt-in', () {
    const p = DnsShieldPolicy(mode: DnsShieldMode.strict);
    expect(p.appliesOnNetwork('any'), isTrue);
    expect(DnsShieldPolicy.modeLabel(DnsShieldMode.strict), 'Strict');
  });
}
