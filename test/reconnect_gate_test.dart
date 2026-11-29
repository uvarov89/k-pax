import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/models/app_settings.dart';
import 'package:pulse_vpn/core/models/connection_models.dart';
import 'package:pulse_vpn/core/state/reconnect_gate.dart';

void main() {
  group('shouldAttempt', () {
    test('only from connected with budget and wantConnected', () {
      expect(
        ReconnectGate.shouldAttempt(
          connectionState: VpnConnectionState.connected,
          wantConnected: true,
          reconnectBudget: 2,
          reconnectInFlight: false,
        ),
        isTrue,
      );
    });

    test('serialized: in-flight drop is ignored', () {
      expect(
        ReconnectGate.shouldAttempt(
          connectionState: VpnConnectionState.connected,
          wantConnected: true,
          reconnectBudget: 2,
          reconnectInFlight: true,
        ),
        isFalse,
      );
    });

    test('fail-closed when budget exhausted', () {
      expect(
        ReconnectGate.shouldAttempt(
          connectionState: VpnConnectionState.connected,
          wantConnected: true,
          reconnectBudget: 0,
          reconnectInFlight: false,
        ),
        isFalse,
      );
    });

    test('user disconnect clears wantConnected → no retry', () {
      expect(
        ReconnectGate.shouldAttempt(
          connectionState: VpnConnectionState.connected,
          wantConnected: false,
          reconnectBudget: 5,
          reconnectInFlight: false,
        ),
        isFalse,
      );
    });

    test('connecting/error/disconnected drops are ignored', () {
      for (final state in [
        VpnConnectionState.connecting,
        VpnConnectionState.disconnecting,
        VpnConnectionState.disconnected,
        VpnConnectionState.error,
      ]) {
        expect(
          ReconnectGate.shouldAttempt(
            connectionState: state,
            wantConnected: true,
            reconnectBudget: 2,
            reconnectInFlight: false,
          ),
          isFalse,
          reason: '$state',
        );
      }
    });
  });

  group('mayContinueLoop', () {
    test('epoch mismatch aborts (new connect supersedes)', () {
      expect(
        ReconnectGate.mayContinueLoop(
          wantConnected: true,
          reconnectBudget: 2,
          epoch: 1,
          activeEpoch: 2,
        ),
        isFalse,
      );
    });

    test('continues only while armed', () {
      expect(
        ReconnectGate.mayContinueLoop(
          wantConnected: true,
          reconnectBudget: 1,
          epoch: 3,
          activeEpoch: 3,
        ),
        isTrue,
      );
    });
  });

  test('initialBudget matches reconnect policy', () {
    expect(ReconnectGate.initialBudget(ReconnectPolicy.normal), 2);
    expect(ReconnectGate.initialBudget(ReconnectPolicy.aggressive), 5);
  });
}
