import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/services/update_manifest.dart';

void main() {
  final key = utf8.encode('release-hmac-test-key');
  final verifier = UpdateManifestVerifier(releaseHmacKey: key);

  final defaultSha = List.filled(64, 'a').join();

  String payload({
    String version = '1.0.85',
    String? sha,
    String url = 'https://github.com/uvarov89/k-pax/releases/download/v1.0.85/k-pax-1.0.85.exe',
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

  test('accepts newer signed artifact and matching bytes', () {
    final bytes = utf8.encode('fake-setup');
    final sha = UpdateManifestVerifier.sha256OfBytes(bytes);
    final body = payload(sha: sha);
    final sig = verifier.sign(body);
    final m = verifier.verify(
      canonicalPayload: body,
      signatureHex: sig,
      expectedBrand: 'kpax',
      expectedPlatform: 'windows',
      installedVersion: '1.0.84',
      artifactBytes: bytes,
    );
    expect(m.version, '1.0.85');
  });

  test('rejects downgrade and equal version', () {
    final body = payload(version: '1.0.83');
    final sig = verifier.sign(body);
    expect(
      () => verifier.verify(
        canonicalPayload: body,
        signatureHex: sig,
        expectedBrand: 'kpax',
        expectedPlatform: 'windows',
        installedVersion: '1.0.84',
      ),
      throwsA(isA<StateError>()),
    );
    final equal = payload(version: '1.0.84');
    final sig2 = verifier.sign(equal);
    expect(
      () => verifier.verify(
        canonicalPayload: equal,
        signatureHex: sig2,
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
        signatureHex: '00' * 32,
        expectedBrand: 'kpax',
        expectedPlatform: 'windows',
        installedVersion: '1.0.84',
      ),
      throwsA(isA<StateError>()),
    );
    final sig = verifier.sign(body);
    expect(
      () => verifier.verify(
        canonicalPayload: body,
        signatureHex: sig,
        expectedBrand: 'xplm',
        expectedPlatform: 'windows',
        installedVersion: '1.0.84',
      ),
      throwsA(isA<StateError>()),
    );
    expect(
      () => verifier.verify(
        canonicalPayload: body,
        signatureHex: sig,
        expectedBrand: 'kpax',
        expectedPlatform: 'android',
        installedVersion: '1.0.84',
      ),
      throwsA(isA<StateError>()),
    );
    expect(
      () => verifier.verify(
        canonicalPayload: body,
        signatureHex: sig,
        expectedBrand: 'kpax',
        expectedPlatform: 'windows',
        installedVersion: '1.0.84',
        artifactBytes: utf8.encode('tampered'),
      ),
      throwsA(isA<StateError>()),
    );
  });
}
