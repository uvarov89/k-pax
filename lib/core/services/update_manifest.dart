import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:pulse_vpn/core/crypto/ed25519_verify.dart';
import 'package:pulse_vpn/core/crypto/trust_roots.dart';
import 'package:pulse_vpn/core/services/windows_update.dart';

/// Signed update artifact descriptor (Ed25519 + anti-downgrade / anti-replay).
///
/// Trust steps (fail closed):
/// 1) Ed25519 over canonical UTF-8 JSON with embedded **public** key.
/// 2) Optional `jti` + `issued_at` must be fresh (anti-replay window).
/// 3) Version must be newer than installed.
/// 4) sha256 of downloaded bytes must match.
class UpdateArtifactManifest {
  const UpdateArtifactManifest({
    required this.version,
    required this.sha256Hex,
    required this.url,
    required this.brand,
    required this.platform,
    this.jti,
    this.issuedAt,
  });

  final String version;
  final String sha256Hex;
  final String url;
  final String brand;
  final String platform;
  final String? jti;
  final DateTime? issuedAt;

  static Map<String, Object?> decodePayload(String jsonBody) {
    final decoded = jsonDecode(jsonBody);
    if (decoded is! Map) {
      throw const FormatException('update manifest: payload not an object');
    }
    return Map<String, Object?>.from(decoded);
  }

  factory UpdateArtifactManifest.fromPayload(Map<String, Object?> payload) {
    final version = payload['version'];
    final sha = payload['sha256'];
    final url = payload['url'];
    final brand = payload['brand'];
    final platform = payload['platform'];
    if (version is! String || version.isEmpty) {
      throw const FormatException('update manifest: bad version');
    }
    if (sha is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(sha.toLowerCase())) {
      throw const FormatException('update manifest: bad sha256');
    }
    if (url is! String || url.isEmpty) {
      throw const FormatException('update manifest: bad url');
    }
    if (brand is! String || brand.isEmpty) {
      throw const FormatException('update manifest: bad brand');
    }
    if (platform is! String ||
        !const {'android', 'windows', 'ios'}.contains(platform)) {
      throw const FormatException('update manifest: bad platform');
    }
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') {
      throw const FormatException('update manifest: url must be https');
    }
    DateTime? issued;
    final issuedRaw = payload['issued_at'];
    if (issuedRaw is String && issuedRaw.isNotEmpty) {
      issued = DateTime.parse(issuedRaw).toUtc();
    }
    final jti = payload['jti'];
    return UpdateArtifactManifest(
      version: version,
      sha256Hex: sha.toLowerCase(),
      url: url,
      brand: brand,
      platform: platform,
      jti: jti is String ? jti : null,
      issuedAt: issued,
    );
  }
}

class UpdateManifestVerifier {
  UpdateManifestVerifier({
    Uint8List? publicKey,
    Ed25519VerifyFnSync? verifyFn,
    this.seenJtis,
    this.maxSkew = const Duration(days: 14),
  }) : publicKey = publicKey ?? TrustRoots.releasePublicKey,
       _ed = Ed25519Verifier(
         publicKeyBytes: publicKey ?? TrustRoots.releasePublicKey,
         verifyFn: verifyFn,
       ) {
    TrustRoots.assertReady(this.publicKey, label: 'release');
  }

  final Uint8List publicKey;
  final Ed25519Verifier _ed;
  final Set<String>? seenJtis;
  final Duration maxSkew;

  Future<bool> signatureValid(
    String canonicalPayload,
    String signatureHex,
  ) =>
      _ed.verifyUtf8Async(canonicalPayload, signatureHex);

  static String sha256OfBytes(List<int> bytes) =>
      sha256.convert(bytes).toString();

  Future<UpdateArtifactManifest> verify({
    required String canonicalPayload,
    required String signatureHex,
    required String expectedBrand,
    required String expectedPlatform,
    required String installedVersion,
    List<int>? artifactBytes,
    DateTime? now,
  }) async {
    if (!await signatureValid(canonicalPayload, signatureHex)) {
      throw StateError('update manifest: signature rejected');
    }
    final manifest = UpdateArtifactManifest.fromPayload(
      UpdateArtifactManifest.decodePayload(canonicalPayload),
    );
    if (manifest.brand != expectedBrand) {
      throw StateError('update manifest: brand mismatch');
    }
    if (manifest.platform != expectedPlatform) {
      throw StateError('update manifest: platform mismatch');
    }
    if (compareNumericVersions(manifest.version, installedVersion) <= 0) {
      throw StateError('update manifest: downgrade or equal refused');
    }
    final clock = (now ?? DateTime.now()).toUtc();
    if (manifest.issuedAt != null) {
      final age = clock.difference(manifest.issuedAt!);
      if (age.isNegative || age > maxSkew) {
        throw StateError('update manifest: issued_at outside skew window');
      }
    }
    final jti = manifest.jti;
    if (jti != null && jti.isNotEmpty) {
      final seen = seenJtis;
      if (seen != null) {
        if (seen.contains(jti)) {
          throw StateError('update manifest: replayed jti');
        }
        seen.add(jti);
      }
    }
    if (artifactBytes != null) {
      final got = sha256OfBytes(artifactBytes);
      if (got != manifest.sha256Hex) {
        throw StateError('update manifest: sha256 mismatch');
      }
    }
    return manifest;
  }
}
