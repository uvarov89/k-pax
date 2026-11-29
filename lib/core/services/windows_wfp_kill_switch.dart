import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Feature-flagged Windows WFP kill switch (roadmap B2).
///
/// **Default OFF.** Never leave a machine-wide BLOCK if enable fails —
/// [enable] clears rules and returns false; callers must flip the settings
/// flag back to false.
///
/// Physical leak matrix (crash/sleep/roam) remains owner status-7.
class WindowsWfpKillSwitch {
  WindowsWfpKillSwitch({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('kpax/wfp');

  final MethodChannel _channel;

  /// Opt-in experimental path. Settings default must stay false.
  static const bool defaultEnabled = false;

  /// Test override: when non-null, replaces [Platform.isWindows] check.
  static bool? debugForceSupported;

  static bool get isPlatformSupported =>
      debugForceSupported ?? (!kIsWeb && Platform.isWindows);

  /// Install allowlist (VPN process + tunnel/loopback) then block other
  /// outbound. On any failure: clear filters and return false.
  Future<bool> enable({required String vpnExecutablePath}) async {
    if (!isPlatformSupported) return false;
    final path = vpnExecutablePath.trim();
    if (path.isEmpty) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('enableKillSwitch', {
        'exePath': path,
      });
      if (ok == true) return true;
      await clear();
      return false;
    } catch (_) {
      await clear();
      return false;
    }
  }

  Future<void> clear() async {
    if (!isPlatformSupported) return;
    try {
      await _channel.invokeMethod<void>('disableKillSwitch');
    } catch (_) {
      // Best-effort clear — never throw into connect/disconnect UI.
    }
  }

  Future<bool> isActive() async {
    if (!isPlatformSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('killSwitchActive') ?? false;
    } catch (_) {
      return false;
    }
  }
}
