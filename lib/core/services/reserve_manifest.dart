import 'dart:convert';
import 'dart:typed_data';

import 'package:pulse_vpn/core/crypto/ed25519_verify.dart';

/// Signed reserve/failover manifest (roadmap B5 — Ed25519).
///
/// Trust model:
/// - Manifest authenticated with server-side Ed25519; app embeds **public** key only.
/// - Unsigned / bad signature / downgrade / stale → refuse (fail closed).
/// - This module does not fetch network; callers supply bytes + public key.
class ReserveManifest {
  const ReserveManifest({
    required this.version,
    required this.issuedAt,
    required this.expiresAt,
    required this.endpoints,
    required this.brand,
  });

  final int version;
  final DateTime issuedAt;
  final DateTime expiresAt;
  final List<String> endpoints;
  final String brand;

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
    return ReserveManifest(
      version: version,
      brand: brand,
      issuedAt: DateTime.parse(issued).toUtc(),
      expiresAt: DateTime.parse(expires).toUtc(),
      endpoints: urls,
    );
  }
}

class ReserveManifestVerifier {
  ReserveManifestVerifier({
    required this.publicKey,
    Ed25519VerifyFn? verifyFn,
  }) : _ed = Ed25519Verifier(
          publicKeyBytes: publicKey,
          verifyFn: verifyFn,
        );

  /// Embedded 32-byte Ed25519 public key (reserve publisher).
  final Uint8List publicKey;
  final Ed25519Verifier _ed;

  /// Reject keys that look like leaked subscription material.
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

  bool signatureValid(String canonicalPayload, String signatureHex) {
    try {
      return _ed.verifyUtf8(canonicalPayload, signatureHex);
    } catch (_) {
      return false;
    }
  }

  /// Fail closed: bad sig, stale, brand mismatch, or downgrade vs minVersion.
  ReserveManifest verify({
    required String canonicalPayload,
    required String signatureHex,
    required String expectedBrand,
    required int minVersion,
    required DateTime now,
  }) {
    if (!signatureValid(canonicalPayload, signatureHex)) {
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
    return manifest;
  }
}
