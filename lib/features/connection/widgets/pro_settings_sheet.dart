import 'package:pulse_vpn/app/theme/kpax_view_colors.dart';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:pulse_vpn/core/models/app_settings.dart';
import 'package:pulse_vpn/core/models/connection_models.dart';
import 'package:pulse_vpn/core/security/kill_switch_capabilities.dart';
import 'package:pulse_vpn/core/services/windows_wfp_kill_switch.dart';
import 'package:pulse_vpn/features/paywall/paywall_screen.dart';
import 'package:pulse_vpn/features/settings/dns_shield_screen.dart';
import 'package:pulse_vpn/features/settings/split_tunnel_screen.dart';
import 'package:pulse_vpn/features/settings/windows_split_screen.dart';
import 'package:pulse_vpn/core/state/vpn_controller.dart';

Future<void> showProSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const ProSettingsSheet(),
  );
}

class ProSettingsSheet extends StatelessWidget {
  const ProSettingsSheet({
    super.key,
    this.embeddedInShell = false,
    this.onOpenDns,
    this.onOpenSplit,
    this.onOpenPaywall,
  });

  /// When true, render as an in-shell page (no modal chrome / no Navigator.pop).
  final bool embeddedInShell;
  final VoidCallback? onOpenDns;
  final VoidCallback? onOpenSplit;
  final VoidCallback? onOpenPaywall;

  @override
  Widget build(BuildContext context) {
    final android = !kIsWeb && Platform.isAndroid;
    final windows = !kIsWeb && Platform.isWindows;
    final controller = context.watch<VpnController>();
    final settings = controller.proSettings;
    final s = controller.strings;
    final locked = !controller.canUseProNetworkTools;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark
        ? KpaxViewColors.bgBottom
        : KpaxViewColors.lightBgBottom;
    final border = isDark ? KpaxViewColors.border : KpaxViewColors.lightBorder;
    final muted = isDark
        ? KpaxViewColors.textMuted
        : KpaxViewColors.lightTextMuted;
    final secondary = isDark
        ? KpaxViewColors.textSecondary
        : KpaxViewColors.lightTextSecondary;

    void openDns() {
      if (onOpenDns != null) {
        onOpenDns!();
        return;
      }
      if (!embeddedInShell) Navigator.of(context).pop();
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const DnsShieldScreen()),
      );
    }

    void openSplit() {
      if (onOpenSplit != null) {
        onOpenSplit!();
        return;
      }
      if (!embeddedInShell) Navigator.of(context).pop();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => android
              ? const SplitTunnelScreen()
              : const WindowsSplitScreen(),
        ),
      );
    }

    void openPay() {
      if (onOpenPaywall != null) {
        onOpenPaywall!();
        return;
      }
      if (!embeddedInShell) Navigator.of(context).pop();
      openPaywall(context);
    }

    final list = AbsorbPointer(
      absorbing: locked,
      child: Opacity(
        opacity: locked ? 0.45 : 1,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, embeddedInShell ? 8 : 0, 20, 16 + bottom),
          shrinkWrap: !embeddedInShell,
          children: [
                    _SectionLabel(s.protocol),
                    const SizedBox(height: 8),
                    _SegmentedChoices<TunnelProtocol>(
                      // Hide experimental WG until outbound wiring ships.
                      values: TunnelProtocol.values
                          .where((p) => !p.isExperimentalUdpTunnel)
                          .toList(),
                      selected: settings.protocol,
                      labelOf: s.protocolLabel,
                      onChanged: (v) => controller.updateProSettings(
                        settings.copyWith(protocol: v),
                      ),
                    ),
                    const SizedBox(height: 20),
                    _SectionLabel(s.networkBypass),
                    const SizedBox(height: 8),
                    _SegmentedChoices<BypassMode>(
                      values: BypassMode.values,
                      selected: settings.bypassMode,
                      labelOf: s.bypassLabel,
                      onChanged: (v) => controller.updateProSettings(
                        settings.copyWith(bypassMode: v),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s.bypassHint(settings.bypassMode),
                      style: TextStyle(color: muted, fontSize: 13, height: 1.4),
                    ),
                    const SizedBox(height: 12),
                    _SettingsTile(
                      title: s.dns,
                      subtitle: settings.dnsAutomatic
                          ? s.dnsThroughTunnel
                          : s.dnsComputer,
                      trailing: Switch(
                        value: settings.dnsAutomatic,
                        onChanged: (v) => controller.updateProSettings(
                          settings.copyWith(dnsAutomatic: v),
                        ),
                      ),
                    ),
                    if (android || windows)
                      _SettingsTile(
                        title: s.splitTunneling,
                        subtitle: s.splitSoon,
                        trailing: Icon(Icons.chevron_right, color: muted),
                        onTap: openSplit,
                      ),
                    _SettingsTile(
                      title: s.killSwitch,
                      subtitle: windows
                          ? (settings.windowsExperimentalWfp
                                ? KillSwitchCapabilities.limitationSummary
                                : s.killSwitchWindowsUnavailable)
                          : s.killSwitchHint,
                      trailing: Switch(
                        value: windows
                            ? (settings.windowsExperimentalWfp &&
                                  settings.killSwitch)
                            : settings.killSwitch,
                        // Windows: experimental WFP only (default OFF). On enable
                        // failure the controller clears filters + flag.
                        onChanged: windows
                            ? (v) async {
                                if (v) {
                                  final ok = await WindowsWfpKillSwitch()
                                        .enable(
                                          vpnExecutablePath:
                                              WindowsWfpKillSwitch
                                                  .defaultTunnelExecutablePath,
                                        );
                                  if (!ok) {
                                    await controller.updateProSettings(
                                      settings.copyWith(
                                        killSwitch: false,
                                        windowsExperimentalWfp: false,
                                      ),
                                    );
                                    return;
                                  }
                                  await controller.updateProSettings(
                                    settings.copyWith(
                                      killSwitch: true,
                                      windowsExperimentalWfp: true,
                                    ),
                                  );
                                } else {
                                  await WindowsWfpKillSwitch().clear();
                                  await controller.updateProSettings(
                                    settings.copyWith(
                                      killSwitch: false,
                                      windowsExperimentalWfp: false,
                                    ),
                                  );
                                }
                              }
                            : (v) => controller.updateProSettings(
                                settings.copyWith(killSwitch: v),
                              ),
                      ),
                    ),
                    _SettingsTile(
                      title: s.protocolFallback,
                      subtitle: s.protocolFallbackHint,
                      trailing: Switch(
                        value: settings.protocolFallback,
                        onChanged: (v) => controller.updateProSettings(
                          settings.copyWith(protocolFallback: v),
                        ),
                      ),
                    ),
                    _SettingsTile(
                      title: 'DNS Shield',
                      subtitle: 'Opt-in tracker block · trusted networks',
                      trailing: const Icon(Icons.chevron_right),
                      onTap: openDns,
                    ),
                    const SizedBox(height: 8),
                    _SectionLabel(s.ipv6),
                    const SizedBox(height: 8),
                    _SegmentedChoices<Ipv6Mode>(
                      values: Ipv6Mode.values,
                      selected: settings.ipv6Mode,
                      labelOf: (v) => v.label(controller.appSettings.language),
                      onChanged: (v) => controller.updateProSettings(
                        settings.copyWith(ipv6Mode: v),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _SectionLabel(s.reconnect),
                    const SizedBox(height: 8),
                    _SegmentedChoices<ReconnectPolicy>(
                      values: ReconnectPolicy.values,
                      selected: settings.reconnectPolicy,
                      labelOf: (v) => v.label(controller.appSettings.language),
                      onChanged: (v) => controller.updateProSettings(
                        settings.copyWith(reconnectPolicy: v),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: border),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: controller.isProbing
                            ? null
                            : () => controller.runNodeProbe(),
                        child: Text(
                          controller.isProbing ? s.testingNodes : s.testNodes,
                        ),
                      ),
                    ),
                    if (controller.lastProbeResults != null) ...[
                      const SizedBox(height: 12),
                      if (controller.lastProbeResults!.isEmpty)
                        Text(
                          s.probeEmpty,
                          style: TextStyle(
                            color: muted,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        )
                      else
                        ...controller.lastProbeResults!.entries.map(
                          (e) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                Text(e.key, style: TextStyle(color: secondary)),
                                const Spacer(),
                                Text(
                                  e.value < 0
                                      ? s.probeNoAnswer
                                      : '${e.value} ms',
                                  style: TextStyle(
                                    color: e.value < 0
                                        ? muted
                                        : KpaxViewColors.accent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            );

    final lockedBanner = locked
        ? Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Material(
              color: KpaxViewColors.surface.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: openPay,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.lock_outline,
                        color: KpaxViewColors.connecting,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.proLockedHint,
                          style: TextStyle(color: muted, fontSize: 13),
                        ),
                      ),
                      Text(
                        s.subscription,
                        style: TextStyle(
                          color: KpaxViewColors.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )
        : null;

    if (embeddedInShell) {
      return ColoredBox(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (lockedBanner != null) lockedBanner,
            Expanded(child: list),
          ],
        ),
      );
    }

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.78,
      ),
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(top: BorderSide(color: border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    s.proMode,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: Icon(Icons.close, color: secondary),
                ),
              ],
            ),
          ),
          if (lockedBanner != null) lockedBanner,
          Flexible(child: list),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: isDark
            ? KpaxViewColors.textSecondary
            : KpaxViewColors.lightTextSecondary,
        letterSpacing: 0.3,
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          color: isDark
              ? KpaxViewColors.textMuted
              : KpaxViewColors.lightTextMuted,
          fontSize: 13,
        ),
      ),
      trailing: trailing,
    );
  }
}

class _SegmentedChoices<T> extends StatelessWidget {
  const _SegmentedChoices({
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
  });

  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: values.map((value) {
        final isSelected = value == selected;
        return ChoiceChip(
          label: Text(labelOf(value)),
          selected: isSelected,
          onSelected: (_) => onChanged(value),
          selectedColor: KpaxViewColors.accentDim,
          backgroundColor: isDark
              ? KpaxViewColors.surface
              : KpaxViewColors.lightSurfaceElevated,
          side: BorderSide(
            color: isSelected
                ? KpaxViewColors.accent
                : (isDark ? KpaxViewColors.border : KpaxViewColors.lightBorder),
          ),
          labelStyle: TextStyle(
            color: isSelected
                ? Colors.white
                : (isDark
                      ? KpaxViewColors.textSecondary
                      : KpaxViewColors.lightTextSecondary),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
          showCheckmark: false,
        );
      }).toList(),
    );
  }
}
