import 'package:pulse_vpn/app/theme/kpax_view_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:pulse_vpn/app/brand/app_brand.dart';
import 'package:pulse_vpn/features/kpax_space/kpax_space_ui.dart';
import 'package:pulse_vpn/features/xplm/widgets/xplm_html_widgets.dart';
import 'package:pulse_vpn/core/models/split_tunnel.dart';
import 'package:pulse_vpn/core/state/vpn_controller.dart';

class WindowsSplitScreen extends StatelessWidget {
  const WindowsSplitScreen({super.key, this.embeddedInShell = false});

  final bool embeddedInShell;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<VpnController>();
    final settings = controller.appSettings;
    final s = controller.strings;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final xplm = AppBrand.current.isXplm;
    final muted = xplm
        ? (isDark ? KpaxViewColors.textMuted : KpaxViewColors.lightTextMuted)
        : KpaxSpaceTokens.secondary;
    final names = settings.splitTunnelPackages;

    final modes = RadioGroup<SplitTunnelMode>(
      groupValue: settings.splitTunnelMode,
      onChanged: (value) {
        if (value != null) {
          controller.updateAppSettings(
            controller.appSettings.copyWith(splitTunnelMode: value),
          );
        }
      },
      child: Column(
        children: [
          for (final mode in SplitTunnelMode.values)
            RadioListTile<SplitTunnelMode>(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              value: mode,
              title: Text(
                switch (mode) {
                  SplitTunnelMode.allApps => s.splitModeAll,
                  SplitTunnelMode.excludeSelected => s.splitModeExclude,
                  SplitTunnelMode.includeOnly => s.splitModeInclude,
                },
                style: TextStyle(
                  fontFamily: xplm ? null : KpaxSpaceTokens.font,
                  color: xplm ? null : KpaxSpaceTokens.foreground,
                ),
              ),
            ),
        ],
      ),
    );
    final body = ListView(
      padding: EdgeInsets.fromLTRB(xplm ? 20 : 24, 8, xplm ? 20 : 24, 24),
      children: [
        if (!xplm && !embeddedInShell)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                IconButton(
                  onPressed: () {
                    if (Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    }
                  },
                  icon: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: KpaxSpaceTokens.foreground,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.splitTunneling,
                    style: const TextStyle(
                      fontSize: 30,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.8,
                      color: KpaxSpaceTokens.foreground,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Text(
          s.splitWindowsNote,
          style: TextStyle(
            color: muted,
            height: 1.35,
            fontFamily: xplm ? null : KpaxSpaceTokens.font,
          ),
        ),
        const SizedBox(height: 8),
        if (xplm)
          XplmHtmlGlass(child: modes)
        else
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFF090E14).withValues(alpha: 0.82),
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: KpaxSpaceTokens.line),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: modes,
          ),
        const SizedBox(height: 12),
        xplm
            ? OutlinedButton(
                onPressed: () => _addProgram(context),
                child: Text(s.splitAddProgram),
              )
            : KpaxSpaceButton(
                label: s.splitAddProgram,
                onPressed: () => _addProgram(context),
              ),
        const SizedBox(height: 10),
        for (final name in names)
          Container(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: xplm ? Colors.transparent : KpaxSpaceTokens.line,
                ),
              ),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: Text(
                name,
                style: TextStyle(
                  fontFamily: xplm ? null : KpaxSpaceTokens.font,
                  color: xplm ? null : KpaxSpaceTokens.foreground,
                ),
              ),
              trailing: IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.close,
                  color: xplm ? null : KpaxSpaceTokens.secondary,
                ),
                onPressed: () {
                  final next = [...names]..remove(name);
                  controller.updateAppSettings(
                    settings.copyWith(splitTunnelPackages: next),
                  );
                },
              ),
            ),
          ),
      ],
    );
    if (embeddedInShell) return body;
    if (xplm) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(s.splitTunneling),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            onPressed: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              }
            },
          ),
        ),
        body: XplmHtmlPage(title: s.splitTunneling, child: body),
      );
    }
    return Theme(
      data: KpaxSpaceTokens.theme,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: KpaxEarthBackground(home: false, child: SafeArea(child: body)),
      ),
    );
  }

  Future<void> _addProgram(BuildContext context) async {
    final controller = context.read<VpnController>();
    final picked = await const MethodChannel(
      'kpax/window',
    ).invokeMethod<String>('pickExe');
    if (picked == null || picked.isEmpty) return;
    final name = picked.split(RegExp(r'[\\/]')).last.trim().toLowerCase();
    if (!name.endsWith('.exe')) return;
    final settings = controller.appSettings;
    if (settings.splitTunnelPackages.contains(name)) return;
    await controller.updateAppSettings(
      settings.copyWith(
        splitTunnelPackages: [...settings.splitTunnelPackages, name],
      ),
    );
  }
}
