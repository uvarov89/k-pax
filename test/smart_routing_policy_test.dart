import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/models/app_settings.dart';
import 'package:pulse_vpn/core/models/connection_models.dart';
import 'package:pulse_vpn/core/models/split_tunnel.dart';
import 'package:pulse_vpn/core/models/tunnel_node.dart';
import 'package:pulse_vpn/core/services/smart_routing_policy.dart';
import 'package:pulse_vpn/core/services/tunnel_config.dart';

void main() {
  const node = TunnelNode(
    countryId: 'de',
    countryCode: 'DE',
    countryName: 'DE',
    kind: TunnelKind.reality,
    host: '203.0.113.10',
    port: 443,
    outbound: {'type': 'vless', 'tag': 'proxy'},
  );

  Map<String, Object?> build({
    Ipv6Mode ipv6 = Ipv6Mode.disabled,
    bool dnsAutomatic = true,
    AppSettings? app,
  }) {
    return jsonDecode(
      buildTunnelConfig(
        node,
        ProSettings(ipv6Mode: ipv6, dnsAutomatic: dnsAutomatic),
        appSettings: app,
      ),
    ) as Map<String, Object?>;
  }

  test('policy honestly denies IPv6 pass-through in every mode', () {
    for (final mode in Ipv6Mode.values) {
      expect(SmartRoutingPolicy.ipv6PassThroughSupported(mode), isFalse);
      expect(SmartRoutingPolicy.mustRejectIpv6InRouteRules(mode), isTrue);
      expect(
        SmartRoutingPolicy.ipv6LimitationSummary(mode),
        contains('IPv4'),
      );
    }
  });

  test('tunnel JSON always rejects IPv6 and hijacks DNS', () {
    for (final mode in Ipv6Mode.values) {
      final cfg = build(ipv6: mode);
      final rules = (cfg['route'] as Map)['rules'] as List;
      expect(
        SmartRoutingPolicy.dnsHijackRequired(ProSettings(ipv6Mode: mode)),
        isTrue,
      );
      expect(
        rules.cast<Map>().any(
          (r) => r['protocol'] == 'dns' && r['action'] == 'hijack-dns',
        ),
        isTrue,
      );
      expect(
        rules.cast<Map>().any(
          (r) => r['ip_version'] == 6 && r['action'] == 'reject',
        ),
        isTrue,
      );
      expect(
        ((cfg['inbounds'] as List).first as Map)['address'],
        ['172.19.0.1/30'],
      );
    }
  });

  test('Windows process split rules appear only when packages selected', () {
    expect(
      SmartRoutingPolicy.windowsProcessSplitSupported(null),
      isFalse,
    );
    const empty = AppSettings(
      splitTunnelMode: SplitTunnelMode.excludeSelected,
      splitTunnelPackages: [],
    );
    expect(SmartRoutingPolicy.windowsProcessSplitSupported(empty), isFalse);

    const withPkgs = AppSettings(
      splitTunnelMode: SplitTunnelMode.excludeSelected,
      splitTunnelPackages: ['chrome.exe'],
    );
    expect(SmartRoutingPolicy.windowsProcessSplitSupported(withPkgs), isTrue);
  });
}
