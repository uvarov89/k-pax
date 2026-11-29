import 'package:flutter/material.dart';
import 'package:pulse_vpn/app/brand/app_brand.dart';

/// Family / business tier UI — **disabled on production** until
/// `KPAX_TIERS_ENABLED=1` on panel and pricing is approved (roadmap G).
class SubscriptionTierScreen extends StatelessWidget {
  const SubscriptionTierScreen({
    super.key,
    this.tiersEnabled = false,
  });

  /// Client mirror of server feature flag (default false).
  final bool tiersEnabled;

  @override
  Widget build(BuildContext context) {
    final brand = AppBrand.current.appName;
    return Scaffold(
      appBar: AppBar(title: Text('Plans · $brand')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!tiersEnabled)
            Card(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: const ListTile(
                title: Text('Family & Business — coming soon'),
                subtitle: Text(
                  'UI and server helpers are ready but disabled until '
                  'pricing and payment checks are approved. Personal plan remains active.',
                ),
              ),
            ),
          _tierTile(
            title: 'Personal',
            subtitle: 'Up to 3 devices · 1 seat',
            enabled: true,
            selected: true,
          ),
          _tierTile(
            title: 'Family',
            subtitle: 'Up to 6 devices · 5 seats',
            enabled: tiersEnabled,
          ),
          _tierTile(
            title: 'Business',
            subtitle: 'Up to 25 devices · 25 seats · admin kick',
            enabled: tiersEnabled,
          ),
          const SizedBox(height: 16),
          Text(
            'Device limits and seat invites are enforced server-side when the '
            'feature flag is on. Cross-brand tokens stay refused.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _tierTile({
    required String title,
    required String subtitle,
    required bool enabled,
    bool selected = false,
  }) {
    return ListTile(
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: selected
          ? const Icon(Icons.check_circle)
          : (enabled ? const Icon(Icons.circle_outlined) : const Text('Off')),
      enabled: enabled || selected,
      onTap: enabled ? () {} : null,
    );
  }
}
