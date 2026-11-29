import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:pulse_vpn/core/crypto/ed25519_verify.dart';
import 'package:pulse_vpn/core/services/windows_update.dart';

/// Signed update artifact descriptor (roadmap B7 — Ed25519).
///
/// Trust steps (fail closed):
/// 1) Ed25519 signature over canonical UTF-8 JSON with embedded **public** key.
/// 2) Version must be newer than installed (reject downgrade/equal).
/// 3) sha256 of downloaded bytes must match.
/// Authenticode / Play signing remain platform-native gates outside this module.
///
/// HMAC roots are no longer accepted in-app.
class UpdateArtifactManifest {
  const UpdateArtifactManifest({
    required this.version,
    required this.sha256Hex,
    required this.url,
    required this.brand,
    required this.platform,
  });

  final String version;
  final String sha256Hex;
  final String url;
  final String brand;
  final String platform; // android | windows | ios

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
    return UpdateArtifactManifest(
      version: version,
      sha256Hex: sha.toLowerCase(),
      url: url,
      brand: brand,
      platform: platform,
    );
  }
}

class UpdateManifestVerifier {
  UpdateManifestVerifier({
    required this.publicKey,
    Ed25519VerifyFn? verifyFn,
  }) : _ed = Ed25519Verifier(
          publicKeyBytes: publicKey,
          verifyFn: verifyFn,
        );

  /// Embedded 32-byte Ed25519 public key (release publisher).
  final Uint8List publicKey;
  final Ed25519Verifier _ed;

  bool signatureValid(String canonicalPayload, String signatureHex) {
    try {
      return _ed.verifyUtf8(canonicalPayload, signatureHex);
    } catch (_) {
      return false;
    }
  }

  static String sha256OfBytes(List<int> bytes) =>
      sha256.convert(bytes).toString();

  /// Verify Ed25519 + brand/platform + newer-than-installed + optional bytes.
  UpdateArtifactManifest verify({
    required String canonicalPayload,
    required String signatureHex,
    required String expectedBrand,
    required String expectedPlatform,
    required String installedVersion,
    List<int>? artifactBytes,
  }) {
    if (!signatureValid(canonicalPayload, signatureHex)) {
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
    if (artifactBytes != null) {
      final got = sha256OfBytes(artifactBytes);
      if (got != manifest.sha256Hex) {
        throw StateError('update manifest: sha256 mismatch');
      }
    }
    return manifest;
  }
}
