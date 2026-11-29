import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/crypto/ed25519_verify.dart';
import 'package:pulse_vpn/core/services/update_manifest.dart';

void main() {
  final pub = Uint8List.fromList(List<int>.generate(32, (i) => i + 1));

  bool mockVerify({
    required Uint8List publicKey,
    required Uint8List message,
    required Uint8List signature,
  }) {
    // Accept only signature bytes all 0xAB (tests control this).
    return signature.length == 64 && signature.every((b) => b == 0xAB);
  }

  final verifier = UpdateManifestVerifier(
    publicKey: pub,
    verifyFn: mockVerify,
  );

  final defaultSha = List.filled(64, 'a').join();
  final goodSig = List.filled(64, 'ab').join();

  String payload({
    String version = '1.0.85',
    String? sha,
    String url =
        'https://github.com/uvarov89/k-pax/releases/download/v1.0.85/k-pax-1.0.85.exe',
    String brand = 'kpax',
    String platform = 'windows',
  }) {
    final shaHex = sha ?? defaultSha;
    return jsonEncode({
      'version': version,
      'sha256': shaHex,
      'url': url,
      'brand': brand,
      'platform': platform,
    });
  }

  test('accepts newer Ed25519-signed artifact and matching bytes', () {
    final bytes = utf8.encode('fake-setup');
    final sha = UpdateManifestVerifier.sha256OfBytes(bytes);
    final body = payload(sha: sha);
    final m = verifier.verify(
      canonicalPayload: body,
      signatureHex: goodSig,
      expectedBrand: 'kpax',
      expectedPlatform: 'windows',
      installedVersion: '1.0.84',
      artifactBytes: bytes,
    );
    expect(m.version, '1.0.85');
  });

  test('rejects downgrade and equal version', () {
    final body = payload(version: '1.0.83');
    expect(
      () => verifier.verify(
        canonicalPayload: body,
        signatureHex: goodSig,
        expectedBrand: 'kpax',
        expectedPlatform: 'windows',
        installedVersion: '1.0.84',
      ),
      throwsA(isA<StateError>()),
    );
    final equal = payload(version: '1.0.84');
    expect(
      () => verifier.verify(
        canonicalPayload: equal,
        signatureHex: goodSig,
        expectedBrand: 'kpax',
        expectedPlatform: 'windows',
        installedVersion: '1.0.84',
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('rejects bad signature, brand, platform, sha', () {
    final body = payload();
    expect(
      () => verifier.verify(
        canonicalPayload: body,
        signatureHex: '00' * 64,
        expectedBrand: 'kpax',
        expectedPlatform: 'windows',
        installedVersion: '1.0.84',
      ),
      throwsA(isA<StateError>()),
    );
    expect(
      () => verifier.verify(
        canonicalPayload: body,
        signatureHex: goodSig,
        expectedBrand: 'xplm',
        expectedPlatform: 'windows',
        installedVersion: '1.0.84',
      ),
      throwsA(isA<StateError>()),
    );
    expect(
      () => verifier.verify(
        canonicalPayload: body,
        signatureHex: goodSig,
        expectedBrand: 'kpax',
        expectedPlatform: 'android',
        installedVersion: '1.0.84',
      ),
      throwsA(isA<StateError>()),
    );
    expect(
      () => verifier.verify(
        canonicalPayload: body,
        signatureHex: goodSig,
        expectedBrand: 'kpax',
        expectedPlatform: 'windows',
        installedVersion: '1.0.84',
        artifactBytes: utf8.encode('tampered'),
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('Ed25519 public key hex decode', () {
    final hex = List.generate(32, (i) => i.toRadixString(16).padLeft(2, '0')).join();
    expect(Ed25519Verifier.decodeHexKey(hex).length, 32);
    expect(() => Ed25519Verifier.decodeHexKey('aa'), throwsFormatException);
  });
}
