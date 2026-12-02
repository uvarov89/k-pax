import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/crypto/ed25519_verify.dart';
import 'package:pulse_vpn/core/crypto/trust_roots.dart';
import 'package:pulse_vpn/core/models/connection_models.dart';
import 'package:pulse_vpn/core/models/tunnel_node.dart';
import 'package:pulse_vpn/core/protocols/wireguard_option.dart';
import 'package:pulse_vpn/core/security/dns_shield_policy.dart';
import 'package:pulse_vpn/core/security/kill_switch_capabilities.dart';
import 'package:pulse_vpn/core/services/dns_shield_engine.dart';
import 'package:pulse_vpn/core/services/reserve_manifest.dart';
import 'package:pulse_vpn/core/services/tunnel_config.dart';
import 'package:pulse_vpn/core/services/vpn_service.dart';
import 'package:pulse_vpn/core/services/windows_wfp_kill_switch.dart';
import 'package:pulse_vpn/core/state/reconnect_gate.dart';

/// PR #72 combined surfaces — hermetic integration (no network).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DNS Shield + ProSettings dnsShieldModeIndex', () {
    test('index selects mode and tunnel reject rules', () {
      final settings = ProSettings(
        dnsShieldModeIndex: DnsShieldMode.standard.index,
        trustedNetworkIds: const ['home-wifi'],
      );
      final modes = DnsShieldMode.values;
      final mode = modes[settings.dnsShieldModeIndex.clamp(0, modes.length - 1)];
      final policy = DnsShieldPolicy(
        mode: mode,
        trustedNetworkIds: settings.trustedNetworkIds.toSet(),
      );
      expect(
        DnsShieldEngine(
          policy: policy,
          standardSuffixes: const ['evil-tracker.example'],
        ).activeSuffixes(networkId: 'home-wifi'),
        isEmpty,
      );

      const node = TunnelNode(
        countryId: 'de',
        countryCode: 'DE',
        countryName: 'DE',
        kind: TunnelKind.reality,
        host: 'front.example',
        port: 443,
        outbound: {'type': 'vless', 'tag': 'proxy'},
      );
      final built = jsonDecode(buildTunnelConfig(node, settings)) as Map;
      final rules = (built['route'] as Map)['rules'] as List;
      expect(
        rules.cast<Map>().any(
          (r) =>
              r['action'] == 'reject' &&
              (r['domain_suffix'] as List?)?.contains('doubleclick.net') == true,
        ),
        isTrue,
      );
    });
  });

  group('Reserve manifest + subscription secret refusal', () {
  late SimpleKeyPair keyPair;
    late Uint8List pub;

    setUp(() async {
      keyPair = await Ed25519().newKeyPair();
      pub = Uint8List.fromList((await keyPair.extractPublicKey()).bytes);
    });

    test('verify manifest and refuse UUID-as-token', () async {
      final payload = jsonEncode({
        'version': 1,
        'brand': 'kpax',
        'issued_at': '2026-11-29T11:00:00Z',
        'expires_at': '2026-11-30T12:00:00Z',
        'endpoints': ['https://reserve.example/'],
        'jti': 'pr72-int',
      });
      final sig = await Ed25519().sign(utf8.encode(payload), keyPair: keyPair);
      final sigHex =
          sig.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      final verifier = ReserveManifestVerifier(publicKey: pub, seenJtis: {});
      final m = await verifier.verify(
        canonicalPayload: payload,
        signatureHex: sigHex,
        expectedBrand: 'kpax',
        minVersion: 1,
        now: DateTime.utc(2026, 11, 29, 12),
      );
      expect(m.endpoints.first, startsWith('https://'));
      expect(
        () => ReserveManifestVerifier.assertNotSubscriptionSecret(
          '123e4567-e89b-12d3-a456-426614174000',
        ),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('TrustRoots', () {
    test('public keys are 32 bytes and assertReady passes', () {
      expect(TrustRoots.releasePublicKey.length, 32);
      expect(TrustRoots.reservePublicKey.length, 32);
      TrustRoots.assertReady(TrustRoots.releasePublicKey, label: 'release');
      TrustRoots.assertReady(TrustRoots.reservePublicKey, label: 'reserve');
    });
  });

  group('TunnelProtocol experimental UDP gating', () {
    test('wireguard/amnezia gated; default auto is not experimental', () {
      expect(TunnelProtocol.wireguard.isExperimentalUdpTunnel, isTrue);
      expect(TunnelProtocol.amneziaWg.isExperimentalUdpTunnel, isTrue);
      expect(TunnelProtocol.auto.isExperimentalUdpTunnel, isFalse);
      expect(WireGuardOption.mayOfferInUi, isFalse);
      expect(WireGuardOption.isSelected(const ProSettings(protocol: TunnelProtocol.wireguard)), isTrue);
      expect(WireGuardOption.engineReady, isFalse);
    });
  });

  group('KillSwitchCapabilities forceDisabled', () {
    tearDown(() {
      WindowsWfpKillSwitch.debugForceSupported = null;
      KillSwitchCapabilities.windowsWfpCodePresent = true;
    });

    test('Windows WFP default off forces kill switch disabled', () {
      WindowsWfpKillSwitch.debugForceSupported = true;
      expect(WindowsWfpKillSwitch.defaultEnabled, isFalse);
      expect(KillSwitchCapabilities.forceDisabled(), isTrue);
      expect(
        KillSwitchCapabilities.forceDisabled(windowsExperimentalWfp: true),
        isFalse,
      );
    });
  });

  group('SoftProbe / reconnect gate', () {
    test('MockVpnService SoftProbe fail + reconnect budget fail-closed', () async {
      final service = MockVpnService(probeShouldFail: true, connectDelayMs: 0);
      expect(service.verifyConnectivity, throwsA(isA<StateError>()));
      expect(
        ReconnectGate.shouldAttempt(
          connectionState: VpnConnectionState.connected,
          wantConnected: true,
          reconnectBudget: 0,
          reconnectInFlight: false,
        ),
        isFalse,
      );
    });
  });
}