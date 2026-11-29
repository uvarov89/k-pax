import 'dart:io';

import 'package:flutter/foundation.dart';

/// Honest kill-switch capability matrix (roadmap P0.6).
///
/// This is **not** device acceptance evidence. Physical leak tests
/// (crash/sleep/roam/reboot/DNS/IP/IPv6) remain open until run on real devices.
enum KillSwitchSupport {
  /// No persistent fail-closed path (Windows WFP not shipped; web N/A).
  unavailable,

  /// Platform APIs exist in-tree; device leak matrix not yet signed off.
  implementedUnverified,
}

class KillSwitchCapabilities {
  KillSwitchCapabilities._();

  static KillSwitchSupport get current {
    if (kIsWeb) return KillSwitchSupport.unavailable;
    if (Platform.isWindows) return KillSwitchSupport.unavailable;
    if (Platform.isAndroid || Platform.isIOS) {
      return KillSwitchSupport.implementedUnverified;
    }
    return KillSwitchSupport.unavailable;
  }

  /// Settings/connect must never claim fail-closed when unsupported.
  static bool get forceDisabled =>
      current == KillSwitchSupport.unavailable;

  static String get limitationSummary {
    switch (current) {
      case KillSwitchSupport.unavailable:
        if (!kIsWeb && Platform.isWindows) {
          return 'Windows: persistent WFP fail-closed kill switch is not implemented; '
              'UI must stay off and must not claim traffic is held after a drop.';
        }
        return 'Kill switch unavailable on this platform.';
      case KillSwitchSupport.implementedUnverified:
        return 'Android/iOS kill-switch code paths exist; physical leak matrix '
            '(crash/sleep/roam/reboot/DNS/IP/IPv6) is not signed off.';
    }
  }
}
