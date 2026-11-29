import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/crypto/ed25519_verify.dart';
import 'package:pulse_vpn/core/crypto/trust_roots.dart';

void main() {
  group('dual-root acceptance window', () {
    late SimpleKeyPair oldPair;
    late SimpleKeyPair newPair;
    late Uint8List oldPub;
    late Uint8List newPub;

    setUp(() async {
      oldPair = await Ed25519().newKeyPair();
      newPair = await Ed25519().newKeyPair();
      oldPub = Uint8List.fromList((await oldPair.extractPublicKey()).bytes);
      newPub = Uint8List.fromList((await newPair.extractPublicKey()).bytes);
    });

    test('verifies with either key during rotation', () async {
      const body = '{"version":1,"brand":"kpax"}';
      final sigOld = await Ed25519().sign(utf8.encode(body), keyPair: oldPair);
      final sigHex =
          sigOld.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

      final dual = Ed25519DualRootVerifier(publicKeys: [newPub, oldPub]);
      expect(await dual.verifyUtf8Async(body, sigHex), isTrue);

      final newOnly = Ed25519DualRootVerifier(publicKeys: [newPub]);
      expect(await newOnly.verifyUtf8Async(body, sigHex), isFalse);
    });

    test('embedded TrustRoots keys are never all-zero', () {
      TrustRoots.assertReady(TrustRoots.releasePublicKey, label: 'release');
      TrustRoots.assertReady(TrustRoots.reservePublicKey, label: 'reserve');
    });
  });
}