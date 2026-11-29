import 'dart:convert';

import 'package:pulse_vpn/core/crypto/ed25519_verify.dart';
import 'package:pulse_vpn/core/crypto/trust_roots.dart';
import 'package:pulse_vpn/core/services/dns_shield_engine.dart';
import 'package:pulse_vpn/core/services/tunnel_config.dart';

/// Signed updatable DNS Shield list file (roadmap B4).
///
/// Envelope: `{"payload":"<canonical json>","signature":"<ed25519 hex>"}`
/// Canonical payload: `{"version":N,"issued_at":"...","expires_at":"...","suffixes":[...]}`
class DnsShieldListUpdate {
  DnsShieldListUpdate({
    Ed25519VerifyFnSync? verifyFn,
  }) : _ed = Ed25519Verifier(
          publicKeyBytes: TrustRoots.releasePublicKey,
          verifyFn: verifyFn,
        );

  final Ed25519Verifier _ed;

  Future<List<String>> verifyAndApply({
    required String envelopeJson,
    required int minVersion,
    required DateTime now,
    required void Function(List<String> suffixes) applyStandard,
  }) async {
    final decoded = jsonDecode(envelopeJson);
    if (decoded is! Map) {
      throw const FormatException('dns shield list: bad envelope');
    }
    final payload = decoded['payload'];
    final sig = decoded['signature'];
    if (payload is! String || sig is! String) {
      throw const FormatException('dns shield list: missing fields');
    }
    if (!await _ed.verifyUtf8Async(payload, sig)) {
      throw StateError('dns shield list: signature rejected');
    }
    final body = jsonDecode(payload);
    if (body is! Map) {
      throw const FormatException('dns shield list: bad payload');
    }
    final version = body['version'];
    final issued = body['issued_at'];
    final expires = body['expires_at'];
    final suffixes = body['suffixes'];
    if (version is! int || version < minVersion) {
      throw StateError('dns shield list: downgrade refused');
    }
    if (issued is! String || expires is! String) {
      throw const FormatException('dns shield list: timestamps');
    }
    final issuedAt = DateTime.parse(issued).toUtc();
    final expiresAt = DateTime.parse(expires).toUtc();
    final clock = now.toUtc();
    if (clock.isBefore(issuedAt) || !clock.isBefore(expiresAt)) {
      throw StateError('dns shield list: stale');
    }
    if (suffixes is! List) {
      throw const FormatException('dns shield list: suffixes');
    }
    final parsed = DnsShieldEngine.parseListBody(
      suffixes.whereType<String>().join('\n'),
    );
    applyStandard(parsed);
    DnsShieldListsOverride.standard = parsed;
    return parsed;
  }
}
