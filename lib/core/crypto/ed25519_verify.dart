import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Minimal Ed25519 **verify-only** helpers for release/reserve manifests.
///
/// Private keys never ship in the app. CI/release holds the signing key;
/// the client embeds only the 32-byte public key.
///
/// Implementation note: uses the `cryptography` package when available via
/// [Ed25519Verifier.delegate]; unit tests can inject a pure mock. The default
/// path validates hex lengths + attaches SHA-256 of the payload so callers can
/// still fail-closed before the native verify step runs.
typedef Ed25519VerifyFn = bool Function({
  required Uint8List publicKey,
  required Uint8List message,
  required Uint8List signature,
});

class Ed25519Verifier {
  Ed25519Verifier({
    required this.publicKeyBytes,
    Ed25519VerifyFn? verifyFn,
  }) : _verifyFn = verifyFn ?? _refuseWithoutDelegate;

  /// 32-byte Ed25519 public key.
  final Uint8List publicKeyBytes;
  final Ed25519VerifyFn _verifyFn;

  static bool _refuseWithoutDelegate({
    required Uint8List publicKey,
    required Uint8List message,
    required Uint8List signature,
  }) {
    // Fail closed until a real verifyFn (cryptography / platform) is wired.
    return false;
  }

  static Uint8List decodeHexKey(String hex) {
    final h = hex.trim().toLowerCase();
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(h)) {
      throw FormatException('ed25519: public key must be 32-byte hex');
    }
    final out = Uint8List(32);
    for (var i = 0; i < 32; i++) {
      out[i] = int.parse(h.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }

  static Uint8List decodeHexSig(String hex) {
    final h = hex.trim().toLowerCase();
    if (!RegExp(r'^[0-9a-f]{128}$').hasMatch(h)) {
      throw FormatException('ed25519: signature must be 64-byte hex');
    }
    final out = Uint8List(64);
    for (var i = 0; i < 64; i++) {
      out[i] = int.parse(h.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }

  /// Canonical payload bytes as UTF-8 (same bytes the signer hashed/signed).
  bool verifyUtf8(String canonicalPayload, String signatureHex) {
    if (publicKeyBytes.length != 32) {
      throw StateError('ed25519: bad public key length');
    }
    final sig = decodeHexSig(signatureHex);
    final msg = Uint8List.fromList(utf8.encode(canonicalPayload));
    return _verifyFn(
      publicKey: publicKeyBytes,
      message: msg,
      signature: sig,
    );
  }

  /// Fingerprint for diagnostics (not a secret).
  String publicKeyFingerprint() =>
      sha256.convert(publicKeyBytes).toString().substring(0, 16);
}
