import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/services/windows_wfp_kill_switch.dart';

/// Fail-closed contract for Windows WFP kill switch (roadmap P0.6 / PR #72).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    WindowsWfpKillSwitch.debugForceSupported = true;
  });

  tearDown(() {
    WindowsWfpKillSwitch.debugForceSupported = null;
  });

  test('defaultEnabled is false (opt-in experimental only)', () {
    expect(WindowsWfpKillSwitch.defaultEnabled, isFalse);
  });

  test('enable failure clears filters (disableKillSwitch)', () async {
    var disableCalls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('kpax/wfp'), (call) async {
      if (call.method == 'enableKillSwitch') return false;
      if (call.method == 'disableKillSwitch') {
        disableCalls++;
        return null;
      }
      return null;
    });
    final ks = WindowsWfpKillSwitch();
    expect(await ks.enable(vpnExecutablePath: r'C:\vpn\kpax.exe'), isFalse);
    expect(disableCalls, greaterThanOrEqualTo(1));
  });

  test('touchHeartbeat method exists and is best-effort', () async {
    var touched = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('kpax/wfp'), (call) async {
      if (call.method == 'touchHeartbeat') {
        touched++;
      }
      return null;
    });
  final ks = WindowsWfpKillSwitch();
    await ks.touchHeartbeat();
    expect(touched, 1);
  });
}