import 'dart:typed_data';

import 'package:pulse_vpn/core/crypto/ed25519_verify.dart';

/// Embedded **public** Ed25519 roots only (roadmap B7).
///
/// Matching private keys: GitHub Actions secrets
/// `KPAX_RELEASE_ED25519_SK_HEX` / `KPAX_RESERVE_ED25519_SK_HEX`
/// (generated offline; never committed).
class TrustRoots {
  TrustRoots._();

  /// Release update manifest publisher (shared brands until split).
  static const String releasePublicKeyHex =
      'b9195d51af9fed802bea92fcf94acc23337cc627d554cc64a89052ffbf7d544e';

  /// Reserve / failover manifest publisher.
  static const String reservePublicKeyHex =
      'b68a3651496f2a7b0c2bc83056bd59752a781f7b6878a61d26a3d88f811d6cbb';

  static Uint8List get releasePublicKey =>
      Ed25519Verifier.decodeHexKey(releasePublicKeyHex);

  static Uint8List get reservePublicKey =>
      Ed25519Verifier.decodeHexKey(reservePublicKeyHex);

  static void assertReady(Uint8List key, {required String label}) {
    if (key.length != 32) {
      throw StateError('$label: bad length');
    }
    if (key.every((b) => b == 0)) {
      throw StateError('$label: unset public key');
    }
  }
}
