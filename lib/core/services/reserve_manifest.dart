import 'dart:convert';
import 'dart:typed_data';

import 'package:pulse_vpn/core/crypto/ed25519_verify.dart';
import 'package:pulse_vpn/core/crypto/trust_roots.dart';

/// Signed reserve/failover manifest (Ed25519).
class ReserveManifest {
  const ReserveManifest({
    required this.version,
    required this.issuedAt,
    required this.expiresAt,
    required this.endpoints,
    required this.brand,
    this.jti,
  });

  final int version;
  final DateTime issuedAt;
  final DateTime expiresAt;
  final List<String> endpoints;
  final String brand;
  final String? jti;

  bool isFresh(DateTime now) =>
      !now.isBefore(issuedAt) && now.isBefore(expiresAt);

  static Map<String, Object?> decodePayload(String jsonBody) {
    final decoded = jsonDecode(jsonBody);
    if (decoded is! Map) {
      throw const FormatException('reserve manifest: payload not an object');
    }
    return Map<String, Object?>.from(decoded);
  }

  factory ReserveManifest.fromPayload(Map<String, Object?> payload) {
    final version = payload['version'];
    final brand = payload['brand'];
    final issued = payload['issued_at'];
    final expires = payload['expires_at'];
    final endpoints = payload['endpoints'];
    if (version is! int || version < 1) {
      throw const FormatException('reserve manifest: bad version');
    }
    if (brand is! String || brand.isEmpty) {
      throw const FormatException('reserve manifest: bad brand');
    }
    if (issued is! String || expires is! String) {
      throw const FormatException('reserve manifest: bad timestamps');
    }
    if (endpoints is! List || endpoints.isEmpty) {
      throw const FormatException('reserve manifest: endpoints required');
    }
    final urls = <String>[];
    for (final e in endpoints) {
      if (e is! String || e.isEmpty) {
        throw const FormatException('reserve manifest: bad endpoint');
      }
      final uri = Uri.tryParse(e);
      if (uri == null || uri.scheme != 'https') {
        throw const FormatException('reserve manifest: endpoint must be https');
      }
      urls.add(e);
    }
    final jti = payload['jti'];
    return ReserveManifest(
      version: version,
      brand: brand,
      issuedAt: DateTime.parse(issued).toUtc(),
      expiresAt: DateTime.parse(expires).toUtc(),
      endpoints: urls,
      jti: jti is String ? jti : null,
    );
  }
}

class ReserveManifestVerifier {
  ReserveManifestVerifier({
    Uint8List? publicKey,
    Ed25519VerifyFnSync? verifyFn,
    this.seenJtis,
  }) : publicKey = publicKey ?? TrustRoots.reservePublicKey,
       _ed = Ed25519Verifier(
         publicKeyBytes: publicKey ?? TrustRoots.reservePublicKey,
         verifyFn: verifyFn,
       ) {
    TrustRoots.assertReady(this.publicKey, label: 'reserve');
  }

  final Uint8List publicKey;
  final Ed25519Verifier _ed;
  final Set<String>? seenJtis;

  static void assertNotSubscriptionSecret(String material) {
    final t = material.trim();
    if (t.isEmpty) {
      throw StateError('reserve key missing');
    }
    if (RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(t)) {
      throw StateError('reserve key must not be a subscription UUID');
    }
    if (t.startsWith('http://') || t.startsWith('https://')) {
      throw StateError('reserve key must not be a subscription URL');
    }
  }

  Future<bool> signatureValid(
    String canonicalPayload,
    String signatureHex,
  ) =>
      _ed.verifyUtf8Async(canonicalPayload, signatureHex);

  Future<ReserveManifest> verify({
    required String canonicalPayload,
    required String signatureHex,
    required String expectedBrand,
    required int minVersion,
    required DateTime now,
  }) async {
    if (!await signatureValid(canonicalPayload, signatureHex)) {
      throw StateError('reserve manifest: signature rejected');
    }
    final manifest = ReserveManifest.fromPayload(
      ReserveManifest.decodePayload(canonicalPayload),
    );
    if (manifest.brand != expectedBrand) {
      throw StateError('reserve manifest: brand mismatch');
    }
    if (manifest.version < minVersion) {
      throw StateError('reserve manifest: downgrade refused');
    }
    if (!manifest.isFresh(now.toUtc())) {
      throw StateError('reserve manifest: expired or not yet valid');
    }
    final jti = manifest.jti;
    if (jti != null && jti.isNotEmpty && seenJtis != null) {
      if (seenJtis!.contains(jti)) {
        throw StateError('reserve manifest: replayed jti');
      }
      seenJtis!.add(jti);
    }
    return manifest;
  }
}
