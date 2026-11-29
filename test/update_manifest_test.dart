import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/services/update_manifest.dart';

void main() {
  late SimpleKeyPair keyPair;
  late Uint8List pub;
  late UpdateManifestVerifier verifier;
  final seen = <String>{};

  setUp(() async {
    keyPair = await Ed25519().newKeyPair();
    final simple = await keyPair.extractPublicKey();
    pub = Uint8List.fromList(simple.bytes);
    seen.clear();
    verifier = UpdateManifestVerifier(publicKey: pub, seenJtis: seen);
  });

  Future<String> sign(String body) async {
    final sig = await Ed25519().sign(utf8.encode(body), keyPair: keyPair);
    return sig.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  String payload({
    String version = '1.0.85',
    String? sha,
    String url =
        'https://github.com/uvarov89/k-pax/releases/download/v1.0.85/k-pax-1.0.85.exe',
    String brand = 'kpax',
    String platform = 'windows',
    String? jti,
    String? issuedAt,
  }) {
    final shaHex = sha ?? List.filled(64, 'a').join();
    return jsonEncode({
      'version': version,
      'sha256': shaHex,
      'url': url,
      'brand': brand,
      'platform': platform,
      if (jti case final value?) 'jti': value,
      if (issuedAt case final value?) 'issued_at': value,
    });
  }

  test('accepts newer Ed25519-signed artifact and matching bytes', () async {
    final bytes = utf8.encode('fake-setup');
    final sha = UpdateManifestVerifier.sha256OfBytes(bytes);
    final body = payload(
      sha: sha,
      jti: 'j1',
      issuedAt: DateTime.now().toUtc().toIso8601String(),
    );
    final sig = await sign(body);
    final m = await verifier.verify(
      canonicalPayload: body,
      signatureHex: sig,
      expectedBrand: 'kpax',
      expectedPlatform: 'windows',
      installedVersion: '1.0.84',
      artifactBytes: bytes,
    );
    expect(m.version, '1.0.85');
  });

  test('rejects downgrade, replay jti, bad signature', () async {
    final body = payload(version: '1.0.83', jti: 'j2');
    final sig = await sign(body);
    await expectLater(
      () => verifier.verify(
        canonicalPayload: body,
        signatureHex: sig,
        expectedBrand: 'kpax',
        expectedPlatform: 'windows',
        installedVersion: '1.0.84',
      ),
      throwsA(isA<StateError>()),
    );
    final ok = payload(
      jti: 'replay',
      issuedAt: DateTime.now().toUtc().toIso8601String(),
    );
    final sigOk = await sign(ok);
    await verifier.verify(
      canonicalPayload: ok,
      signatureHex: sigOk,
      expectedBrand: 'kpax',
      expectedPlatform: 'windows',
      installedVersion: '1.0.84',
    );
    await expectLater(
      () => verifier.verify(
        canonicalPayload: ok,
        signatureHex: sigOk,
        expectedBrand: 'kpax',
        expectedPlatform: 'windows',
        installedVersion: '1.0.84',
      ),
      throwsA(isA<StateError>()),
    );
    await expectLater(
      () => verifier.verify(
        canonicalPayload: ok,
        signatureHex: '00' * 64,
        expectedBrand: 'kpax',
        expectedPlatform: 'windows',
        installedVersion: '1.0.84',
      ),
      throwsA(isA<StateError>()),
    );
  });
}
