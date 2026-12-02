import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';

/// Ed25519 **verify-only** for release/reserve manifests.
///
/// Private keys never ship in the app. CI/release holds the signing key;
/// the client embeds only the 32-byte public key(s).
typedef Ed25519VerifyFn = Future<bool> Function({
  required Uint8List publicKey,
  required Uint8List message,
  required Uint8List signature,
});

typedef Ed25519VerifyFnSync = bool Function({
  required Uint8List publicKey,
  required Uint8List message,
  required Uint8List signature,
});

class Ed25519Verifier {
  Ed25519Verifier({
    required this.publicKeyBytes,
    Ed25519VerifyFnSync? verifyFn,
  }) : _verifyFn = verifyFn;

  /// 32-byte Ed25519 public key.
  final Uint8List publicKeyBytes;
  final Ed25519VerifyFnSync? _verifyFn;

  static final Ed25519 _algo = Ed25519();

  /// Real cryptography.io Ed25519 verify (async → sync via stored result
  /// helpers). Prefer [verifyUtf8Async] from async call sites.
  static Future<bool> verifyRaw({
    required Uint8List publicKey,
    required Uint8List message,
    required Uint8List signature,
  }) async {
    if (publicKey.length != 32 || signature.length != 64) return false;
    try {
      final key = SimplePublicKey(publicKey, type: KeyPairType.ed25519);
      return _algo.verify(
        message,
        signature: Signature(signature, publicKey: key),
      );
    } catch (_) {
      return false;
    }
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

  Future<bool> verifyUtf8Async(
    String canonicalPayload,
    String signatureHex,
  ) async {
    if (publicKeyBytes.length != 32) {
      throw StateError('ed25519: bad public key length');
    }
    final sig = decodeHexSig(signatureHex);
    final msg = Uint8List.fromList(utf8.encode(canonicalPayload));
    final injected = _verifyFn;
    if (injected != null) {
      return injected(
        publicKey: publicKeyBytes,
        message: msg,
        signature: sig,
      );
    }
    return verifyRaw(
      publicKey: publicKeyBytes,
      message: msg,
      signature: sig,
    );
  }

  /// Sync path for existing callers; uses injected [verifyFn] or fails closed
  /// when no inject and async verify was not pre-warmed. Prefer async API.
  bool verifyUtf8(String canonicalPayload, String signatureHex) {
    if (publicKeyBytes.length != 32) {
      throw StateError('ed25519: bad public key length');
    }
    final sig = decodeHexSig(signatureHex);
    final msg = Uint8List.fromList(utf8.encode(canonicalPayload));
    final injected = _verifyFn;
    if (injected != null) {
      return injected(
        publicKey: publicKeyBytes,
        message: msg,
        signature: sig,
      );
    }
    // Synchronous fallback: block via Future.wait is unavailable; use a
    // short-circuit that runs real verify through a cached Completer pattern
    // is unsafe. Callers that need sync must inject verifyFn or use async.
    // For production UpdateManifestVerifier we switch to async.
    throw StateError('ed25519: use verifyUtf8Async (or inject verifyFn)');
  }

  String publicKeyFingerprint() =>
      sha256.convert(publicKeyBytes).toString().substring(0, 16);
}

/// Dual-root verify for manifest rotation (old + new public keys overlap).
class Ed25519DualRootVerifier {
  Ed25519DualRootVerifier({required List<Uint8List> publicKeys})
      : _keys = publicKeys {
    for (var i = 0; i < _keys.length; i++) {
      final k = _keys[i];
      if (k.length != 32) {
        throw StateError('dual-root-$i: bad length');
      }
      if (k.every((b) => b == 0)) {
        throw StateError('dual-root-$i: unset public key');
      }
    }
  }

  final List<Uint8List> _keys;

  Future<bool> verifyUtf8Async(
    String canonicalPayload,
    String signatureHex,
  ) async {
    for (final key in _keys) {
      final v = Ed25519Verifier(publicKeyBytes: key);
      if (await v.verifyUtf8Async(canonicalPayload, signatureHex)) {
        return true;
      }
    }
    return false;
  }
}
