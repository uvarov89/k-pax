import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Feature-flagged Windows WFP kill switch (roadmap P0.6 / B2).
///
/// **Default OFF.** Persistent WFP filters + `HKLM\SOFTWARE\K-Pax\KillSwitch`
/// Armed state survive UI/VPN-engine process death (fail-closed). Optional
/// `KpaxWfpWatchdog` service re-asserts filters while Armed=1.
///
/// Explicit [clear] / uninstall `--uninstall-cleanup` restores network.
/// Enable failure never leaves a partial BLOCK — filters are cleared and
/// callers must flip the settings flag back to false.
///
/// Physical leak matrix (crash/sleep/roam/reboot) remains owner status-7.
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

  static String get defaultTunnelExecutablePath {
    final appExe = File(Platform.resolvedExecutable);
    return '${appExe.parent.path}\\sing-box.exe';
  }

  /// Install allowlist (VPN process + loopback) then block other outbound.
  /// On any failure: clear filters and return false.
  Future<bool> enable({required String vpnExecutablePath}) async {
    if (!isPlatformSupported) return false;
    final path = vpnExecutablePath.trim();
    if (path.isEmpty) return false;
    if (!File(path).existsSync()) return false;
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

  /// Optional UI heartbeat for the watchdog (Armed sessions).
  Future<void> touchHeartbeat() async {
    if (!isPlatformSupported) return;
    try {
      await _channel.invokeMethod<void>('touchHeartbeat');
    } catch (_) {}
  }
}
