import 'package:pulse_vpn/app/theme/kpax_view_colors.dart';
import 'package:flutter/material.dart';

import 'package:pulse_vpn/core/models/connection_models.dart';

class ModeToggle extends StatelessWidget {
  const ModeToggle({
    super.key,
    required this.mode,
    required this.onChanged,
    required this.simpleLabel,
    required this.proLabel,
  });

  final AppUserMode mode;
  final ValueChanged<AppUserMode> onChanged;
  final String simpleLabel;
  final String proLabel;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: (isDark ? KpaxViewColors.surface : KpaxViewColors.lightSurface)
            .withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? KpaxViewColors.border : KpaxViewColors.lightBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Segment(
            label: simpleLabel,
            selected: mode == AppUserMode.simple,
            onTap: () => onChanged(AppUserMode.simple),
          ),
          _Segment(
            label: proLabel,
            selected: mode == AppUserMode.pro,
            onTap: () => onChanged(AppUserMode.pro),
          ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedBg = isDark
        ? KpaxViewColors.surfaceElevated
        : KpaxViewColors.lightSurfaceElevated;
    final selectedFg = isDark
        ? KpaxViewColors.textPrimary
        : KpaxViewColors.lightTextPrimary;
    final idleFg = isDark
        ? KpaxViewColors.textSecondary
        : KpaxViewColors.lightTextSecondary;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? selectedBg : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? selectedFg : idleFg,
          ),
        ),
      ),
    );
  }
}
