import 'dart:convert';
import 'dart:typed_data';

import 'package:pulse_vpn/core/crypto/ed25519_verify.dart';
import 'package:pulse_vpn/core/crypto/trust_roots.dart';
import 'package:pulse_vpn/core/services/reserve_manifest.dart';

typedef ReserveHttpGet = Future<String> Function(Uri url);

class ReserveClient {
  ReserveClient({
    Uint8List? publicKey,
    required this.httpGet,
    Ed25519VerifyFnSync? verifyFn,
    Set<String>? seenJtis,
  }) : publicKey = publicKey ?? TrustRoots.reservePublicKey,
       _verifier = ReserveManifestVerifier(
         publicKey: publicKey ?? TrustRoots.reservePublicKey,
         verifyFn: verifyFn,
         seenJtis: seenJtis,
       );

  final Uint8List publicKey;
  final ReserveHttpGet httpGet;
  final ReserveManifestVerifier _verifier;

  Future<ReserveManifest> fetchVerified({
    required Uri manifestUrl,
    required String expectedBrand,
    required int minVersion,
    DateTime? now,
  }) async {
    if (manifestUrl.scheme != 'https' &&
        manifestUrl.host != 'localhost' &&
        !manifestUrl.host.endsWith('.localhost')) {
      throw StateError('reserve: manifest URL must be https');
    }
    // Never attach subscription tokens to reserve fetches.
    final body = await httpGet(manifestUrl);
    final decoded = jsonDecode(body);
    if (decoded is! Map) {
      throw StateError('reserve: bad envelope');
    }
    final map = Map<String, Object?>.from(decoded);
    final payload = map['payload'];
    final sig = map['signature'];
    if (payload is! String || sig is! String) {
      throw StateError('reserve: missing payload/signature');
    }
    if (payload.contains('token') &&
        RegExp(r'[0-9a-fA-F-]{36}').hasMatch(payload)) {
      // Defense in depth: refuse manifests that embed UUID-looking secrets.
      throw StateError('reserve: payload must not carry subscription material');
    }
    return _verifier.verify(
      canonicalPayload: payload,
      signatureHex: sig,
      expectedBrand: expectedBrand,
      minVersion: minVersion,
      now: now ?? DateTime.now().toUtc(),
    );
  }

  static String? primaryApiBase(ReserveManifest manifest) {
    for (final e in manifest.endpoints) {
      final u = Uri.tryParse(e);
      if (u != null && u.scheme == 'https') {
        return '${u.scheme}://${u.host}${u.hasPort ? ':${u.port}' : ''}';
      }
    }
    return null;
  }
}
