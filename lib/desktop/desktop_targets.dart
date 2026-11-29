import 'dart:io';

import 'package:flutter/foundation.dart';

/// macOS / Linux Flutter targets beyond docs (roadmap G).
///
/// Skeleton only: detect platform and expose feature flags. Store submit and
/// full VPN plugins remain owner-gated. Does not block mobile CI.
class DesktopTargets {
  DesktopTargets._();

  static bool get isDesktopOs {
    if (kIsWeb) return false;
    return Platform.isMacOS || Platform.isLinux || Platform.isWindows;
  }

  static bool get macosSkeleton => !kIsWeb && Platform.isMacOS;
  static bool get linuxSkeleton => !kIsWeb && Platform.isLinux;

  /// VPN engine wiring for macOS/Linux is not production-ready.
  static bool get vpnEngineSupported {
    if (kIsWeb) return false;
    return Platform.isAndroid || Platform.isIOS || Platform.isWindows;
  }

  static String statusLine() {
    if (vpnEngineSupported) return 'vpn_engine_supported';
    if (macosSkeleton) return 'macos_skeleton';
    if (linuxSkeleton) return 'linux_skeleton';
    return 'unsupported';
  }
}
