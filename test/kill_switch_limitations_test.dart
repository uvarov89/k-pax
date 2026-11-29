import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/models/connection_models.dart';
import 'package:pulse_vpn/core/security/kill_switch_capabilities.dart';
import 'package:pulse_vpn/core/services/settings_repository.dart';
import 'package:pulse_vpn/core/services/windows_platform.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('capability matrix is honest about Windows', () {
    if (kIsWeb) return;
    if (Platform.isWindows) {
      expect(
        KillSwitchCapabilities.current,
        KillSwitchSupport.unavailable,
      );
      expect(KillSwitchCapabilities.forceDisabled, isTrue);
      expect(
        KillSwitchCapabilities.limitationSummary,
        contains('WFP'),
      );
    }
  });

  test('Android/iOS remain implementedUnverified until device matrix', () {
    if (kIsWeb) return;
    if (Platform.isAndroid || Platform.isIOS) {
      expect(
        KillSwitchCapabilities.current,
        KillSwitchSupport.implementedUnverified,
      );
      expect(KillSwitchCapabilities.forceDisabled, isFalse);
      expect(
        KillSwitchCapabilities.limitationSummary,
        contains('not signed off'),
      );
    }
  });

  test('Windows never hydrates killSwitch from prefs', () async {
    if (kIsWeb || !Platform.isWindows) return;
    SharedPreferences.setMockInitialValues({'kill_switch': true});
    SettingsRepository.preferPlaintextForTests = true;
    addTearDown(() => SettingsRepository.preferPlaintextForTests = false);
    final settings = await SettingsRepository().loadProSettings();
    expect(settings.killSwitch, isFalse);
  });

  test('WindowsFirewall.blockOutboundExceptApp stays a no-op', () async {
    // Contract: must not install machine-wide BLOCK rules.
    await WindowsFirewall.blockOutboundExceptApp();
  });

  test('ProSettings copy can still express killSwitch for non-Windows', () {
    const on = ProSettings(killSwitch: true);
    expect(on.copyWith(killSwitch: false).killSwitch, isFalse);
  });
}
