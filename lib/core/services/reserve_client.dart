import 'dart:convert';
import 'dart:typed_data';

import 'package:pulse_vpn/core/crypto/ed25519_verify.dart';
import 'package:pulse_vpn/core/services/reserve_manifest.dart';

/// Fetches + verifies reserve manifests when the primary panel fails (B5).
///
/// Network I/O is injected so unit tests stay offline.
typedef ReserveHttpGet = Future<String> Function(Uri url);

class ReserveClient {
  ReserveClient({
    required this.publicKey,
    required this.httpGet,
    Ed25519VerifyFn? verifyFn,
  }) : _verifier = ReserveManifestVerifier(
          publicKey: publicKey,
          verifyFn: verifyFn,
        );

  final Uint8List publicKey;
  final ReserveHttpGet httpGet;
  final ReserveManifestVerifier _verifier;

  /// GET [manifestUrl], verify Ed25519, return endpoint list for brand.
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
    return _verifier.verify(
      canonicalPayload: payload,
      signatureHex: sig,
      expectedBrand: expectedBrand,
      minVersion: minVersion,
      now: now ?? DateTime.now().toUtc(),
    );
  }

  /// First https base from a verified manifest (for subscription/API retry).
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
