import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/services/reserve_client.dart';
import 'package:pulse_vpn/core/services/reserve_manifest.dart';

void main() {
  test('ReserveClient verifies and exposes https base without tokens', () async {
    final kp = await Ed25519().newKeyPair();
    final pub = Uint8List.fromList((await kp.extractPublicKey()).bytes);
    final payload = jsonEncode({
      'version': 1,
      'brand': 'kpax',
      'issued_at': '2026-11-29T11:00:00Z',
      'expires_at': '2026-11-30T12:00:00Z',
      'endpoints': ['https://backup.example/'],
      'jti': 't1',
    });
    final sig = await Ed25519().sign(utf8.encode(payload), keyPair: kp);
    final sigHex =
        sig.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    final envelope = jsonEncode({'payload': payload, 'signature': sigHex});

    final client = ReserveClient(
      publicKey: pub,
      httpGet: (url) async {
        expect(url.path, contains('manifest'));
        expect(url.query, isEmpty);
        return envelope;
      },
      seenJtis: {},
    );
    final m = await client.fetchVerified(
      manifestUrl: Uri.parse('https://k-pax.space/reserve/manifest'),
      expectedBrand: 'kpax',
      minVersion: 1,
      now: DateTime.utc(2026, 11, 29, 12),
    );
    expect(ReserveClient.primaryApiBase(m), 'https://backup.example');
    ReserveManifestVerifier.assertNotSubscriptionSecret('ok-key');
  });
}
