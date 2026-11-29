import 'dart:io';

import 'package:flutter/foundation.dart';

/// macOS / Linux Flutter targets (roadmap #29 / G).
///
/// Buildable test shells via `flutter create --platforms=macos,linux`.
/// VPN / TUN / SoftProbe gates are documented here — not claimed production-ready.
class DesktopTargets {
  DesktopTargets._();

  static bool get isDesktopOs {
    if (kIsWeb) return false;
    return Platform.isMacOS || Platform.isLinux || Platform.isWindows;
  }

  static bool get macosShell =>
      !kIsWeb && Platform.isMacOS && _featureFlag('KPAX_MACOS_SHELL', defaultOn: true);

  static bool get linuxShell =>
      !kIsWeb && Platform.isLinux && _featureFlag('KPAX_LINUX_SHELL', defaultOn: true);

  /// sing-box / Packet Tunnel on Windows; NE on macOS; capabilities+systemd on Linux (TBD).
  static bool get vpnEngineSupported {
    if (kIsWeb) return false;
    return Platform.isAndroid || Platform.isIOS || Platform.isWindows;
  }

  /// macOS: Network Extension entitlement + Developer ID notarization required.
  static bool get macosTunCapable => macosShell && !vpnEngineSupported;

  /// Linux: TUN device + CAP_NET_ADMIN or root-assisted sing-box; polkit UX not shipped.
  static bool get linuxTunCapable => linuxShell && !vpnEngineSupported;

  /// Fail-closed Connected requires SoftProbe success AND proxy-traffic gate (Clash-class).
  /// No device proof for macOS/Linux — do not assert passing SoftProbe in CI here.
  static bool get softProbeGateRequired => macosShell || linuxShell || vpnEngineSupported;

  /// Owner gate before store / signed release on macOS/Linux.
  static bool get desktopReleaseBlocked =>
      (macosShell || linuxShell) && _featureFlag('KPAX_DESKTOP_RELEASE_BLOCKED', defaultOn: true);

  static bool get killSwitchSupported {
    if (kIsWeb) return false;
    if (Platform.isWindows || Platform.isIOS) return true;
    if (Platform.isMacOS) return false; // NE kill semantics TBD
    if (Platform.isLinux) return false; // nftables path — default off
    return false;
  }

  static String tunCapabilityNote() {
    if (Platform.isMacOS) {
      return 'macos: Network Extension system extension; no TUN in Flutter shell alone.';
    }
    if (Platform.isLinux) {
      return 'linux: tun0 via sing-box; needs cap_net_admin or setuid helper — not in skeleton.';
    }
    if (Platform.isWindows) return 'windows: shipped sing-box path';
    return 'mobile_or_other';
  }

  static String softProbeRequirementLine() {
    return 'SoftProbe + proxy-traffic gate required for Connected; macOS/Linux unproven on device.';
  }

  static String statusLine() {
    if (desktopReleaseBlocked && (macosShell || linuxShell)) {
      return 'desktop_buildable_test_only';
    }
    if (vpnEngineSupported) return 'vpn_engine_supported';
    if (macosShell) return 'macos_buildable';
    if (linuxShell) return 'linux_buildable';
    return 'unsupported';
  }

  static bool _featureFlag(String name, {required bool defaultOn}) {
    final raw = String.fromEnvironment(name, defaultValue: '');
    if (raw.isEmpty) return defaultOn;
    final v = raw.toLowerCase();
    return v == '1' || v == 'true' || v == 'yes' || v == 'on';
  }
}