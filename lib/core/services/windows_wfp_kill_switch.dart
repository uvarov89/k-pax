import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Feature-flagged Windows WFP kill switch (roadmap P0.6 / B2).
///
/// **Default OFF** until acceptance. Brand-scoped persistent WFP filters +
/// `HKLM\SOFTWARE\<Brand>\KillSwitch` Armed state survive UI/VPN-engine death
/// (fail-closed). Optional brand watchdog (`KpaxWfpWatchdog` /
/// `XPlmWfpWatchdog`) re-asserts filters while Armed=1.
///
/// Transport exceptions: only the VPN engine (`sing-box.exe`) and loopback.
/// The Flutter UI process is intentionally **not** permitted — SoftProbe must
/// use loopback mixed inbound → sing-box → proxy so clearnet cannot fake
/// Connected. Filter install uses a WFP transaction (atomic).
///
/// Explicit [clear] / uninstall `--uninstall-cleanup` restores network for
/// **this brand only** — simultaneous K-Pax + X-Plm installs do not share
/// provider/sublayer GUIDs, registry paths, or service names.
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
