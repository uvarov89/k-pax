import 'package:pulse_vpn/core/models/app_settings.dart';
import 'package:pulse_vpn/core/models/connection_models.dart';

/// Pure reconnect serialization rules (roadmap P1.3).
///
/// Keeps drop→retry decisions deterministic and testable without native VPN.
/// Device sleep/roam/crash matrix remains a separate acceptance gate.
class ReconnectGate {
  const ReconnectGate._();

  /// Whether a status drop may start a reconnect attempt.
  static bool shouldAttempt({
    required VpnConnectionState connectionState,
    required bool wantConnected,
    required int reconnectBudget,
    required bool reconnectInFlight,
  }) {
    if (connectionState != VpnConnectionState.connected) return false;
    if (reconnectInFlight) return false;
    return wantConnected && reconnectBudget > 0;
  }

  /// Whether an in-progress reconnect loop iteration may continue.
  static bool mayContinueLoop({
    required bool wantConnected,
    required int reconnectBudget,
    required int epoch,
    required int activeEpoch,
  }) {
    if (!wantConnected) return false;
    if (reconnectBudget <= 0) return false;
    if (epoch != activeEpoch) return false;
    return true;
  }

  /// Initial budget after a user/auto connect arm.
  static int initialBudget(ReconnectPolicy policy) {
    return policy == ReconnectPolicy.aggressive ? 5 : 2;
  }
}
