import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:pulse_vpn/core/services/windows_wfp_kill_switch.dart';

/// Honest kill-switch capability matrix (roadmap P0.6 / B2).
///
/// This is **not** device acceptance evidence. Physical leak tests
/// (crash/sleep/roam/reboot/DNS/IP/IPv6) remain open until run on real devices.
enum KillSwitchSupport {
  /// No persistent fail-closed path (web / unsupported OS).
  unavailable,

  /// Platform APIs exist in-tree; device leak matrix not yet signed off.
  implementedUnverified,
}

class KillSwitchCapabilities {
  KillSwitchCapabilities._();

  /// When true, Windows WFP experimental path may be offered (still default OFF
  /// in settings). Physical matrix remains unsigned.
  static bool windowsWfpCodePresent = true;

  static KillSwitchSupport get current {
    if (kIsWeb) return KillSwitchSupport.unavailable;
    if (Platform.isWindows) {
      return windowsWfpCodePresent && WindowsWfpKillSwitch.isPlatformSupported
          ? KillSwitchSupport.implementedUnverified
          : KillSwitchSupport.unavailable;
    }
    if (Platform.isAndroid || Platform.isIOS) {
      return KillSwitchSupport.implementedUnverified;
    }
    return KillSwitchSupport.unavailable;
  }

  /// Settings/connect must never claim fail-closed when unsupported.
  /// Windows: force-disabled unless the user explicitly opts into experimental
  /// WFP ([windowsExperimentalWfp]); default remains off.
  static bool forceDisabled({bool windowsExperimentalWfp = false}) {
    if (current == KillSwitchSupport.unavailable) return true;
    if (!kIsWeb && Platform.isWindows && !windowsExperimentalWfp) {
      return true;
    }
    return false;
  }

  static String get limitationSummary {
    switch (current) {
      case KillSwitchSupport.unavailable:
        return 'Kill switch unavailable on this platform.';
      case KillSwitchSupport.implementedUnverified:
        if (!kIsWeb && Platform.isWindows) {
          return 'Windows WFP kill switch is experimental and default OFF. '
              'When enabled, persistent filters + optional KpaxWfpWatchdog '
              'hold the block if the app/engine crashes; uninstall clears. '
              'Enable failure clears filters and turns the flag off. '
              'Physical leak matrix is not signed off.';
        }
        return 'Android/iOS kill-switch code paths exist; physical leak matrix '
            '(crash/sleep/roam/reboot/DNS/IP/IPv6) is not signed off.';
    }
  }
}
