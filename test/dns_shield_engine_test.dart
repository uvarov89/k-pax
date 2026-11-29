import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/security/dns_shield_policy.dart';
import 'package:pulse_vpn/core/services/dns_shield_engine.dart';

void main() {
  test('default off yields no rules', () {
    const eng = DnsShieldEngine(
      policy: DnsShieldPolicy(),
      standardSuffixes: ['doubleclick.net'],
    );
    expect(eng.activeSuffixes(), isEmpty);
    expect(eng.routeRejectRules(), isEmpty);
  });

  test('standard mode rejects trackers unless trusted network', () {
    final eng = DnsShieldEngine(
      policy: const DnsShieldPolicy(
        mode: DnsShieldMode.standard,
        trustedNetworkIds: {'home-wifi'},
      ),
      standardSuffixes: const ['DoubleClick.NET', '# comment', 'bad path/x'],
    );
    expect(eng.activeSuffixes(), ['doubleclick.net']);
    expect(eng.activeSuffixes(networkId: 'home-wifi'), isEmpty);
    expect(eng.routeRejectRules().single['action'], 'reject');
  });

  test('pause VPN only when opted in on trusted net', () {
    const eng = DnsShieldEngine(
      policy: DnsShieldPolicy(
        mode: DnsShieldMode.strict,
        trustedNetworkIds: {'office'},
      ),
    );
    expect(
      eng.shouldPauseVpnOnTrustedNetwork(
        networkId: 'office',
        pauseVpnOnTrusted: true,
      ),
      isTrue,
    );
    expect(
      eng.shouldPauseVpnOnTrustedNetwork(
        networkId: 'office',
        pauseVpnOnTrusted: false,
      ),
      isFalse,
    );
  });
}
