import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/models/connection_models.dart';
import 'package:pulse_vpn/core/security/kill_switch_capabilities.dart';
import 'package:pulse_vpn/core/services/settings_repository.dart';
import 'package:pulse_vpn/core/services/windows_platform.dart';
import 'package:pulse_vpn/core/services/windows_wfp_kill_switch.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Windows WFP is implementedUnverified but default force-disabled', () {
    if (kIsWeb) return;
    if (Platform.isWindows) {
      expect(
        KillSwitchCapabilities.current,
        KillSwitchSupport.implementedUnverified,
      );
      expect(KillSwitchCapabilities.forceDisabled(), isTrue);
      expect(
        KillSwitchCapabilities.forceDisabled(windowsExperimentalWfp: true),
        isFalse,
      );
      expect(
        KillSwitchCapabilities.limitationSummary,
        contains('experimental'),
      );
      expect(WindowsWfpKillSwitch.defaultEnabled, isFalse);
    }
  });

  test('Android/iOS remain implementedUnverified until device matrix', () {
    if (kIsWeb) return;
    if (Platform.isAndroid || Platform.isIOS) {
      expect(
        KillSwitchCapabilities.current,
        KillSwitchSupport.implementedUnverified,
      );
      expect(KillSwitchCapabilities.forceDisabled(), isFalse);
      expect(
        KillSwitchCapabilities.limitationSummary,
        contains('not signed off'),
      );
    }
  });

  test('Windows never hydrates killSwitch from prefs without WFP flag', () async {
    if (kIsWeb || !Platform.isWindows) return;
    SharedPreferences.setMockInitialValues({'kill_switch': true});
    SettingsRepository.preferPlaintextForTests = true;
    addTearDown(() => SettingsRepository.preferPlaintextForTests = false);
    final settings = await SettingsRepository().loadProSettings();
    expect(settings.killSwitch, isFalse);
    expect(settings.windowsExperimentalWfp, isFalse);
  });

  test('WindowsFirewall.blockOutboundExceptApp stays a no-op', () async {
    await WindowsFirewall.blockOutboundExceptApp();
  });

  test('ProSettings copy can still express killSwitch for non-Windows', () {
    const on = ProSettings(killSwitch: true);
    expect(on.copyWith(killSwitch: false).killSwitch, isFalse);
  });
}
