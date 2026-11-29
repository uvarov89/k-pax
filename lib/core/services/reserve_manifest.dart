import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Signed reserve/failover manifest (roadmap P1.5).
///
/// Trust model:
/// - Manifest is authenticated with a **reserve** HMAC key, never the
///   subscription UUID/token (prevents token leakage into failover channels).
/// - Unsigned / bad signature / downgrade → refuse (fail closed).
/// - This module does not fetch network; callers supply bytes + key material.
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
  ReserveManifestVerifier({required this.reserveHmacKey});

  /// Dedicated reserve key — must not be a subscription token/UUID.
  final List<int> reserveHmacKey;

  /// Reject keys that look like leaked subscription material.
  static void assertNotSubscriptionSecret(String material) {
    final t = material.trim();
    if (t.isEmpty) {
      throw StateError('reserve key missing');
    }
    // UUID form (subscription user ids) refused as reserve HMAC key.
    if (RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(t)) {
      throw StateError('reserve key must not be a subscription UUID');
    }
    if (t.startsWith('http://') || t.startsWith('https://')) {
      throw StateError('reserve key must not be a subscription URL');
    }
  }

  String sign(String canonicalPayload) {
    final hmac = Hmac(sha256, reserveHmacKey);
    return hmac.convert(utf8.encode(canonicalPayload)).toString();
  }

  bool signatureValid(String canonicalPayload, String signatureHex) {
    final expect = sign(canonicalPayload);
    if (expect.length != signatureHex.length) return false;
    var diff = 0;
    for (var i = 0; i < expect.length; i++) {
      diff |= expect.codeUnitAt(i) ^ signatureHex.codeUnitAt(i);
    }
    return diff == 0;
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
