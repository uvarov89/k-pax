import 'package:pulse_vpn/core/models/connection_models.dart';

/// WireGuard / AmneziaWG gating (roadmap C) — non-default, license/CVE gated.
///
/// Does not alter Happ/Hiddify/v2rayN Reality subscription export. Enabling
/// requires an explicit settings choice; connect still falls back to the
/// Reality auto chain until a WG outbound builder ships.
class WireGuardOption {
  const WireGuardOption._();

  static const bool licenseReviewed = false;
  static const bool cveReviewed = false;

  static bool get mayOfferInUi => licenseReviewed && cveReviewed;

  static bool isSelected(ProSettings settings) =>
      settings.protocol.isExperimentalUdpTunnel;

  /// Until outbound builders exist, never claim Connected on WG-only.
  static bool engineReady = false;
}
