import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/services/windows_wfp_kill_switch.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    WindowsWfpKillSwitch.debugForceSupported = true;
  });
  tearDown(() {
    WindowsWfpKillSwitch.debugForceSupported = null;
  });

  test('enable failure clears and returns false', () async {
    var disableCalls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('kpax/wfp'), (call) async {
      if (call.method == 'enableKillSwitch') return false;
      if (call.method == 'disableKillSwitch') {
        disableCalls++;
        return null;
      }
      if (call.method == 'killSwitchActive') return false;
      return null;
    });
    final ks = WindowsWfpKillSwitch();
    final ok = await ks.enable(vpnExecutablePath: r'C:\App\K-Pax.exe');
    expect(ok, isFalse);
    expect(disableCalls, greaterThanOrEqualTo(1));
    expect(WindowsWfpKillSwitch.defaultEnabled, isFalse);
  });

  test('enable success path', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('kpax/wfp'), (call) async {
      if (call.method == 'enableKillSwitch') {
        expect(call.arguments['exePath'], contains('K-Pax'));
        return true;
      }
      if (call.method == 'killSwitchActive') return true;
      return null;
    });
    final ks = WindowsWfpKillSwitch();
    expect(await ks.enable(vpnExecutablePath: r'C:\App\K-Pax.exe'), isTrue);
    expect(await ks.isActive(), isTrue);
  });

  test('empty exe path refuses without calling enable', () async {
    var enableCalls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('kpax/wfp'), (call) async {
      if (call.method == 'enableKillSwitch') {
        enableCalls++;
        return true;
      }
      return null;
    });
    final ks = WindowsWfpKillSwitch();
    expect(await ks.enable(vpnExecutablePath: '  '), isFalse);
    expect(enableCalls, 0);
  });
}
