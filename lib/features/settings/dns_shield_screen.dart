import 'dart:io';
import 'package:pulse_vpn/app/theme/nord_signal_theme.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:pulse_vpn/core/security/dns_shield_policy.dart';
import 'package:pulse_vpn/core/state/vpn_controller.dart';
import 'package:pulse_vpn/app/brand/app_brand.dart';

/// DNS Shield settings for both K-Pax and X-Plm (roadmap B4).
class DnsShieldScreen extends StatelessWidget {
  const DnsShieldScreen({super.key, this.embeddedInShell = false});

  final bool embeddedInShell;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<VpnController>();
    final settings = controller.proSettings;
    final modes = DnsShieldMode.values;
    final modeIdx = settings.dnsShieldModeIndex.clamp(0, modes.length - 1);
    final mode = modes[modeIdx];
    final brand = AppBrand.current.appName;

    final list = ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Opt-in tracker/malware domain blocking inside the tunnel. '
            'No browse-history logging. Trusted networks skip the shield.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Text('Mode', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final m in modes)
                ChoiceChip(
                  label: Text(DnsShieldPolicy.modeLabel(m)),
                  selected: mode == m,
                  onSelected: (_) => controller.updateProSettings(
                    settings.copyWith(dnsShieldModeIndex: m.index),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
          SwitchListTile(
            title: const Text('Pause VPN on trusted networks'),
            subtitle: const Text(
              'When the current network id is marked trusted',
            ),
            value: settings.pauseVpnOnTrustedNetwork,
            onChanged: (v) => controller.updateProSettings(
              settings.copyWith(pauseVpnOnTrustedNetwork: v),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Trusted network IDs',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            settings.trustedNetworkIds.isEmpty
                ? 'None — add Wi‑Fi SSIDs or interface ids below'
                : settings.trustedNetworkIds.join(', '),
          ),
          const SizedBox(height: 8),
          _TrustedNetEditor(
            initial: settings.trustedNetworkIds,
            onSave: (ids) => controller.updateProSettings(
              settings.copyWith(trustedNetworkIds: ids),
            ),
          ),
          if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) ...[
            const SizedBox(height: 24),
            Text(
              'Mobile: shield rules are applied in tunnel JSON when enabled. '
              'Physical leak matrix remains separate acceptance.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      );
    if (embeddedInShell) return list;
    final page = Scaffold(
      backgroundColor: AppBrand.current.isXplm ? null : Colors.transparent,
      appBar: AppBar(title: Text('DNS Shield · $brand')),
      body: list,
    );
    return AppBrand.current.isXplm ? page : NordBackground(child: page);
  }
}

class _TrustedNetEditor extends StatefulWidget {
  const _TrustedNetEditor({required this.initial, required this.onSave});
  final List<String> initial;
  final ValueChanged<List<String>> onSave;

  @override
  State<_TrustedNetEditor> createState() => _TrustedNetEditorState();
}

class _TrustedNetEditorState extends State<_TrustedNetEditor> {
  late final TextEditingController _ctl;

  @override
  void initState() {
    super.initState();
    _ctl = TextEditingController(text: widget.initial.join(', '));
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _ctl,
            decoration: const InputDecoration(
              hintText: 'home-wifi, office',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(
          onPressed: () {
            final ids = _ctl.text
                .split(RegExp(r'[,;\s]+'))
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty && !s.contains('/'))
                .toList();
            widget.onSave(ids);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
