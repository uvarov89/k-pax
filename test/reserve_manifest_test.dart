import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/services/reserve_manifest.dart';

void main() {
  final pub = Uint8List(32);
  bool mockVerify({
    required Uint8List publicKey,
    required Uint8List message,
    required Uint8List signature,
  }) {
    return signature.length == 64 && signature.every((b) => b == 0xCD);
  }

  final verifier = ReserveManifestVerifier(
    publicKey: pub,
    verifyFn: mockVerify,
  );
  final goodSig = List.filled(64, 'cd').join();
  final now = DateTime.utc(2026, 11, 29, 12);

  String payload({
    int version = 2,
    String brand = 'kpax',
    String issued = '2026-11-29T11:00:00Z',
    String expires = '2026-11-30T12:00:00Z',
    List<String> endpoints = const ['https://reserve.example/a'],
  }) {
    return jsonEncode({
      'version': version,
      'brand': brand,
      'issued_at': issued,
      'expires_at': expires,
      'endpoints': endpoints,
    });
  }

  test('accepts valid Ed25519-signed manifest', () {
    final body = payload();
    final m = verifier.verify(
      canonicalPayload: body,
      signatureHex: goodSig,
      expectedBrand: 'kpax',
      minVersion: 1,
      now: now,
    );
    expect(m.endpoints, ['https://reserve.example/a']);
    expect(m.version, 2);
  });

  test('rejects bad signature', () {
    final body = payload();
    expect(
      () => verifier.verify(
        canonicalPayload: body,
        signatureHex: '00' * 64,
        expectedBrand: 'kpax',
        minVersion: 1,
        now: now,
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('rejects brand mismatch and downgrade', () {
    final body = payload(version: 1, brand: 'xplm');
    expect(
      () => verifier.verify(
        canonicalPayload: body,
        signatureHex: goodSig,
        expectedBrand: 'kpax',
        minVersion: 1,
        now: now,
      ),
      throwsA(isA<StateError>()),
    );
    final body2 = payload(version: 1);
    expect(
      () => verifier.verify(
        canonicalPayload: body2,
        signatureHex: goodSig,
        expectedBrand: 'kpax',
        minVersion: 2,
        now: now,
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('rejects expired and non-https endpoints', () {
    final expired = payload(expires: '2026-11-29T11:30:00Z');
    expect(
      () => verifier.verify(
        canonicalPayload: expired,
        signatureHex: goodSig,
        expectedBrand: 'kpax',
        minVersion: 1,
        now: now,
      ),
      throwsA(isA<StateError>()),
    );
    expect(
      () => ReserveManifest.fromPayload(
        ReserveManifest.decodePayload(
          payload(endpoints: ['http://insecure.example/a']),
        ),
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('refuses subscription UUID/URL as reserve material', () {
    expect(
      () => ReserveManifestVerifier.assertNotSubscriptionSecret(
        '123e4567-e89b-12d3-a456-426614174000',
      ),
      throwsA(isA<StateError>()),
    );
    expect(
      () => ReserveManifestVerifier.assertNotSubscriptionSecret(
        'https://sub.example/s/token',
      ),
      throwsA(isA<StateError>()),
    );
    ReserveManifestVerifier.assertNotSubscriptionSecret('ok-reserve-secret');
  });
}
