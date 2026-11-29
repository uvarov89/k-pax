import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/models/app_settings.dart';
import 'package:pulse_vpn/core/models/connection_models.dart';
import 'package:pulse_vpn/core/models/server_location.dart';
import 'package:pulse_vpn/core/models/tunnel_node.dart';
import 'package:pulse_vpn/core/services/vpn_service.dart';

void main() {
  test('MockVpnService SoftProbe failure is explicit', () async {
    final service = MockVpnService(probeShouldFail: true, connectDelayMs: 0);
    await service.connect(
      location: ServerLocation.catalog.first,
      settings: const ProSettings(),
      appSettings: const AppSettings(),
      node: const TunnelNode(
        countryId: 'de',
        countryCode: 'DE',
        countryName: 'DE',
        kind: TunnelKind.reality,
        host: 'example.invalid',
        port: 443,
        outbound: {},
      ),
    );
    expect(service.verifyConnectivity, throwsA(isA<StateError>()));
  });

  test('MockVpnService SoftProbe success is default', () async {
    final service = MockVpnService(connectDelayMs: 0);
    final result = await service.verifyConnectivity();
    expect(service.verifyCalls, 1);
    expect(result.ok, isTrue);
    expect(result.ip, isNotEmpty);
  });
}
