import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:pulse_vpn/core/state/vpn_controller.dart';
import 'package:pulse_vpn/core/models/connection_models.dart';
import 'package:pulse_vpn/features/paywall/paywall_screen.dart';
import 'package:pulse_vpn/features/connection/widgets/pro_settings_sheet.dart';
import 'package:pulse_vpn/features/kpax_space/kpax_space_ui.dart';

/// Live subscription notices and session information retained from HomeScreen.
class KpaxSpaceHomeDetails extends StatelessWidget {
  const KpaxSpaceHomeDetails({super.key, required this.onAccount});
  final VoidCallback onAccount;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<VpnController>();
    final s = c.strings;
    String? notice;
    String? label;
    VoidCallback? action;
    if (c.isLoginWaiting) {
      notice = c.loginChannel == 'telegram'
          ? s.waitingTelegramConfirm
          : s.waitingEmailConfirm;
      label = c.loginChannel == 'telegram' ? s.openBotConfirm : s.account;
      action = () async {
        final bot = c.loginBotUrl;
        if (c.loginChannel == 'telegram' && bot != null && bot.isNotEmpty) {
          await launchUrl(Uri.parse(bot), mode: LaunchMode.externalApplication);
        } else {
          onAccount();
        }
      };
    } else if (c.needsLink) {
      notice = s.openProfileForAccess;
      label = s.account;
      action = onAccount;
    } else if (c.subscriptionLoadFailed) {
      notice = s.subscriptionNetworkFailed;
      label = s.retry;
      action = () => c.reloadSubscription();
    } else if (!c.account.hasAccess) {
      notice = c.isKPaxSubscription ? s.paywallTitle : s.providerExpired;
      label = c.isKPaxSubscription ? s.seePlans : s.account;
      action = c.isKPaxSubscription
          ? () => openPaywall(context, fromExpired: true)
          : onAccount;
    } else if (c.showRefreshSubscriptionNotice) {
      notice = s.refreshSubscriptionNotice;
      label = c.isRefreshingServers ? '…' : s.refreshSubscriptionAction;
      action = c.isRefreshingServers
          ? null
          : () => c.refreshSubscriptionFromNotice();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (c.isConnected) ...[
          Text(
            c.sessionLabel,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: KpaxSpaceTokens.secondary,
              fontSize: 13,
            ),
          ),
          Text(
            c.trafficStatsLabel,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: KpaxSpaceTokens.secondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (notice != null) ...[
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              notice,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                color: KpaxSpaceTokens.secondary,
              ),
            ),
          ),
          Wrap(
            spacing: 12,
            children: [
              TextButton(onPressed: action, child: Text(label!)),
              if (c.showRefreshSubscriptionNotice &&
                  !c.subscriptionLoadFailed &&
                  !c.needsLink &&
                  !c.isLoginWaiting &&
                  c.account.hasAccess)
                TextButton(
                  onPressed: c.dismissRefreshSubscriptionNotice,
                  child: Text(s.dismissNotice),
                ),
            ],
          ),
        ],
        TextButton.icon(
          onPressed: () async {
            await c.setUserMode(AppUserMode.pro);
            if (context.mounted) await showProSettingsSheet(context);
          },
          icon: const Icon(Icons.tune_outlined, size: 18),
          label: Text(s.openProSettings),
        ),
      ],
    );
  }
}
