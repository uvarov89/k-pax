import 'package:pulse_vpn/app/theme/kpax_view_colors.dart';
import 'package:flutter/material.dart';
import 'package:pulse_vpn/app/brand/app_brand.dart';
import 'package:provider/provider.dart';
import 'package:pulse_vpn/features/kpax_space/kpax_space_ui.dart';
import 'package:pulse_vpn/features/xplm/widgets/xplm_html_widgets.dart';
import 'package:pulse_vpn/core/models/split_tunnel.dart';
import 'package:pulse_vpn/core/services/installed_apps_catalog.dart';
import 'package:pulse_vpn/core/state/vpn_controller.dart';
import 'dart:typed_data';

class SplitTunnelScreen extends StatefulWidget {
  const SplitTunnelScreen({super.key, this.embeddedInShell = false});

  final bool embeddedInShell;

  @override
  State<SplitTunnelScreen> createState() => _SplitTunnelScreenState();
}

class _SplitTunnelScreenState extends State<SplitTunnelScreen> {
  final _catalog = InstalledAppsCatalog();
  final _search = TextEditingController();

  List<InstalledAppItem> _apps = [];
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadApps();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadApps() async {
    setState(() => _loading = true);
    final apps = await _catalog.load(withIcons: true);
    if (!mounted) return;
    setState(() {
      _apps = apps;
      _loading = false;
    });
  }

  List<InstalledAppItem> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _apps;
    return _apps
        .where(
          (app) =>
              app.name.toLowerCase().contains(q) ||
              app.packageName.toLowerCase().contains(q),
        )
        .toList();
  }

  Future<void> _setMode(SplitTunnelMode mode) async {
    final controller = context.read<VpnController>();
    final settings = controller.appSettings;
    await controller.updateAppSettings(
      settings.copyWith(splitTunnelMode: mode),
    );
  }

  Future<void> _togglePackage(String packageName) async {
    final controller = context.read<VpnController>();
    final settings = controller.appSettings;
    final selected = [...settings.splitTunnelPackages];
    if (selected.contains(packageName)) {
      selected.remove(packageName);
    } else {
      selected.add(packageName);
    }
    await controller.updateAppSettings(
      settings.copyWith(splitTunnelPackages: selected),
    );
  }

  Future<void> _addSuggested() async {
    final controller = context.read<VpnController>();
    final settings = controller.appSettings;
    final installed = _apps.map((e) => e.packageName).toSet();
    final next = {...settings.splitTunnelPackages};
    for (final pkg in suggestedBypassPackages) {
      if (installed.contains(pkg)) next.add(pkg);
    }
    await controller.updateAppSettings(
      settings.copyWith(
        splitTunnelMode: SplitTunnelMode.excludeSelected,
        splitTunnelPackages: next.toList()..sort(),
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(controller.strings.splitSuggestedAdded)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<VpnController>();
    final s = controller.strings;
    final settings = controller.appSettings;
    final mode = settings.splitTunnelMode;
    final selected = settings.splitTunnelPackages.toSet();
    final xplm = AppBrand.current.isXplm;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = xplm
        ? (isDark ? KpaxViewColors.textMuted : KpaxViewColors.lightTextMuted)
        : KpaxSpaceTokens.secondary;
    final surface = xplm
        ? (isDark ? KpaxViewColors.surface : KpaxViewColors.lightSurface)
        : const Color(0xFF090E14);
    final border = xplm
        ? (isDark ? KpaxViewColors.border : KpaxViewColors.lightBorder)
        : KpaxSpaceTokens.line;
    final secondary = xplm
        ? KpaxViewColors.textSecondary
        : KpaxSpaceTokens.foreground;

    final body = Column(
      children: [
        if (!xplm && !widget.embeddedInShell)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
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
        Expanded(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  xplm ? 16 : 24,
                  xplm ? 8 : 4,
                  xplm ? 16 : 24,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.splitTunnelHint,
                      style: TextStyle(
                        color: muted,
                        height: 1.35,
                        fontFamily: xplm ? null : KpaxSpaceTokens.font,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: surface.withValues(alpha: xplm ? 0.95 : 0.82),
                        borderRadius: BorderRadius.circular(xplm ? 12 : 3),
                        border: Border.all(color: border),
                      ),
                      child: Column(
                        children: [
                          _ModeTile(
                            title: s.splitModeAll,
                            subtitle: s.splitModeAllHint,
                            selected: mode == SplitTunnelMode.allApps,
                            onTap: () => _setMode(SplitTunnelMode.allApps),
                            kpax: !xplm,
                          ),
                          Divider(height: 1, color: border),
                          _ModeTile(
                            title: s.splitModeExclude,
                            subtitle: s.splitModeExcludeHint,
                            selected: mode == SplitTunnelMode.excludeSelected,
                            onTap: () =>
                                _setMode(SplitTunnelMode.excludeSelected),
                            kpax: !xplm,
                          ),
                          Divider(height: 1, color: border),
                          _ModeTile(
                            title: s.splitModeInclude,
                            subtitle: s.splitModeIncludeHint,
                            selected: mode == SplitTunnelMode.includeOnly,
                            onTap: () => _setMode(SplitTunnelMode.includeOnly),
                            kpax: !xplm,
                          ),
                        ],
                      ),
                    ),
                    if (mode != SplitTunnelMode.allApps) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Text(
                            s.splitSelectedCount(selected.length),
                            style: TextStyle(
                              color: secondary,
                              fontWeight: FontWeight.w600,
                              fontFamily: xplm ? null : KpaxSpaceTokens.font,
                            ),
                          ),
                          const Spacer(),
                          if (xplm)
                            TextButton(
                              onPressed: _loading ? null : _addSuggested,
                              child: Text(s.splitAddSuggested),
                            )
                          else
                            OutlinedButton(
                              onPressed: _loading ? null : _addSuggested,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: KpaxSpaceTokens.accent,
                                side: const BorderSide(
                                  color: KpaxSpaceTokens.line,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              child: Text(s.splitAddSuggested),
                            ),
                        ],
                      ),
                      TextField(
                        controller: _search,
                        onChanged: (v) => setState(() => _query = v),
                        style: TextStyle(
                          color: xplm ? null : KpaxSpaceTokens.foreground,
                          fontFamily: xplm ? null : KpaxSpaceTokens.font,
                        ),
                        decoration: InputDecoration(
                          hintText: s.splitSearchHint,
                          hintStyle: TextStyle(
                            color: muted,
                            fontFamily: xplm ? null : KpaxSpaceTokens.font,
                          ),
                          prefixIcon: Icon(
                            Icons.search,
                            color: xplm ? null : KpaxSpaceTokens.secondary,
                          ),
                          filled: true,
                          fillColor: surface.withValues(
                            alpha: xplm ? 0.9 : 0.82,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(xplm ? 12 : 3),
                            borderSide: BorderSide(color: border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(xplm ? 12 : 3),
                            borderSide: BorderSide(color: border),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              if (mode == SplitTunnelMode.allApps)
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        s.splitAllSelectedHint,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: muted,
                          fontFamily: xplm ? null : KpaxSpaceTokens.font,
                        ),
                      ),
                    ),
                  ),
                )
              else if (_loading)
                Expanded(
                  child: Center(
                    child: CircularProgressIndicator(
                      color: xplm ? null : KpaxSpaceTokens.accent,
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.separated(
                    padding: EdgeInsets.fromLTRB(
                      xplm ? 16 : 24,
                      0,
                      xplm ? 16 : 24,
                      24,
                    ),
                    itemCount: _filtered.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final app = _filtered[index];
                      final isSelected = selected.contains(app.packageName);
                      return Material(
                        color: surface.withValues(alpha: xplm ? 0.92 : 0.82),
                        borderRadius: BorderRadius.circular(xplm ? 12 : 3),
                        child: CheckboxListTile(
                          value: isSelected,
                          onChanged: (_) => _togglePackage(app.packageName),
                          secondary: _AppIcon(bytes: app.icon, kpax: !xplm),
                          title: Text(
                            app.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: xplm ? null : KpaxSpaceTokens.foreground,
                              fontFamily: xplm ? null : KpaxSpaceTokens.font,
                            ),
                          ),
                          subtitle: Text(
                            app.packageName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: muted,
                              fontSize: 12,
                              fontFamily: xplm ? null : KpaxSpaceTokens.font,
                            ),
                          ),
                          checkColor: xplm ? null : KpaxSpaceTokens.background,
                          activeColor: xplm
                              ? Theme.of(
                                  context,
                                ).colorScheme.primary.withValues(alpha: .18)
                              : KpaxSpaceTokens.accent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(xplm ? 12 : 3),
                            side: BorderSide(
                              color: isSelected
                                  ? (xplm
                                        ? Theme.of(context).colorScheme.primary
                                        : KpaxSpaceTokens.accent)
                                  : border,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    xplm ? 16 : 24,
                    0,
                    xplm ? 16 : 24,
                    12,
                  ),
                  child: Text(
                    s.splitAppliesNote,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: muted,
                      fontSize: 12,
                      fontFamily: xplm ? null : KpaxSpaceTokens.font,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
    if (widget.embeddedInShell) return body;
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
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.kpax = false,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  final bool kpax;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      onTap: onTap,
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontFamily: kpax ? KpaxSpaceTokens.font : null,
          color: kpax ? KpaxSpaceTokens.foreground : null,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12,
          fontFamily: kpax ? KpaxSpaceTokens.font : null,
          color: kpax ? KpaxSpaceTokens.secondary : null,
        ),
      ),
      trailing: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_off,
        color: selected
            ? (kpax
                  ? KpaxSpaceTokens.accent
                  : Theme.of(context).colorScheme.primary)
            : (kpax ? KpaxSpaceTokens.secondary : KpaxViewColors.textMuted),
      ),
    );
  }
}

class _AppIcon extends StatelessWidget {
  const _AppIcon({this.bytes, this.kpax = false});

  final Uint8List? bytes;
  final bool kpax;

  @override
  Widget build(BuildContext context) {
    if (bytes == null || bytes!.isEmpty) {
      return CircleAvatar(
        radius: 18,
        backgroundColor: kpax
            ? const Color(0xFF090E14)
            : KpaxViewColors.surfaceElevated,
        child: Icon(
          Icons.android,
          size: 18,
          color: kpax ? KpaxSpaceTokens.foreground : null,
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.memory(
        bytes!,
        width: 36,
        height: 36,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => const CircleAvatar(
          radius: 18,
          child: Icon(Icons.android, size: 18),
        ),
      ),
    );
  }
}
