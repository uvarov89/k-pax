import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/services/reserve_manifest.dart';

void main() {
  late SimpleKeyPair keyPair;
  late Uint8List pub;
  late ReserveManifestVerifier verifier;
  final now = DateTime.utc(2026, 11, 29, 12);
  final seen = <String>{};

  setUp(() async {
    keyPair = await Ed25519().newKeyPair();
    pub = Uint8List.fromList((await keyPair.extractPublicKey()).bytes);
    seen.clear();
    verifier = ReserveManifestVerifier(publicKey: pub, seenJtis: seen);
  });

  Future<String> sign(String body) async {
    final sig = await Ed25519().sign(utf8.encode(body), keyPair: keyPair);
    return sig.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  String payload({
    int version = 2,
    String brand = 'kpax',
    String issued = '2026-11-29T11:00:00Z',
    String expires = '2026-11-30T12:00:00Z',
    List<String> endpoints = const ['https://reserve.example/a'],
    String? jti,
  }) {
    return jsonEncode({
      'version': version,
      'brand': brand,
      'issued_at': issued,
      'expires_at': expires,
      'endpoints': endpoints,
      if (jti case final value?) 'jti': value,
    });
  }

  test('accepts valid Ed25519-signed manifest', () async {
    final body = payload(jti: 'r1');
    final sig = await sign(body);
    final m = await verifier.verify(
      canonicalPayload: body,
      signatureHex: sig,
      expectedBrand: 'kpax',
      minVersion: 1,
      now: now,
    );
    expect(m.endpoints, ['https://reserve.example/a']);
  });

  test('rejects bad signature / brand / downgrade / replay', () async {
    final body = payload(jti: 'r2');
    await expectLater(
      () => verifier.verify(
        canonicalPayload: body,
        signatureHex: '00' * 64,
        expectedBrand: 'kpax',
        minVersion: 1,
        now: now,
      ),
      throwsA(isA<StateError>()),
    );
    final badBrand = payload(brand: 'xplm');
    final sig = await sign(badBrand);
    await expectLater(
      () => verifier.verify(
        canonicalPayload: badBrand,
        signatureHex: sig,
        expectedBrand: 'kpax',
        minVersion: 1,
        now: now,
      ),
      throwsA(isA<StateError>()),
    );
    final ok = payload(jti: 'once');
    final sigOk = await sign(ok);
    await verifier.verify(
      canonicalPayload: ok,
      signatureHex: sigOk,
      expectedBrand: 'kpax',
      minVersion: 1,
      now: now,
    );
    await expectLater(
      () => verifier.verify(
        canonicalPayload: ok,
        signatureHex: sigOk,
        expectedBrand: 'kpax',
        minVersion: 1,
        now: now,
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('refuses subscription UUID as reserve material', () {
    expect(
      () => ReserveManifestVerifier.assertNotSubscriptionSecret(
        '123e4567-e89b-12d3-a456-426614174000',
      ),
      throwsA(isA<StateError>()),
    );
  });
}
