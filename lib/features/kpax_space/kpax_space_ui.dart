import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:pulse_vpn/features/kpax_space/kpax_space_catalog.dart';
import 'package:pulse_vpn/features/kpax_space/kpax_space_icons.dart';

/// Presentation only. Bind data/actions to the existing K-Pax controller.
/// Do not wrap X-Plm in this theme or replace the production entrypoint.
enum KpaxSpacePhase {
  disconnected,
  connecting,
  connected,
  disconnecting,
  error,
  expired,
}

enum KpaxSpaceTab { home, servers, account }

abstract final class KpaxSpaceTokens {
  // Exact Full-Review.html palette.
  static const background = Color(0xFF05080C);
  static const foreground = Color(0xFFF2F0E8);
  static const secondary = Color(0xFF969BA3);
  static const muted = Color(0xFF657380);
  /// Outer power ring / btn border (`#3b444d`).
  static const line = Color(0xFF3B444D);
  /// Row / footer / phone hairline (`#29343f`).
  static const hairline = Color(0xFF29343F);
  static const accent = Color(0xFF9CE7ED);
  static const error = Color(0xFFE7A0A0);
  /// Connecting status / joining caption (`#d1c6aa`).
  static const pending = Color(0xFFD1C6AA);
  /// Idle status dot (`#87919c`).
  static const idleDot = Color(0xFF87919C);
  static const panel = Color(0xFF0B1119);
  static const notice = Color(0xFF101923);
  static const toggleOff = Color(0xFF30373D);
  static const toggleKnobOff = Color(0xFFB0B7BF);
  static const toggleOn = Color(0xFF51747A);
  static const chipActiveBorder = Color(0xFF50717B);
  static const font = 'KpaxManrope';
  static const earth = 'assets/kpax_space/earth-horizon.jpg';
  static const page = 24.0;
  static const tap = 48.0;
  static const phoneWidth = 390.0;
  static ThemeData get theme => ThemeData(
    useMaterial3: true,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: background,
    fontFamily: font,
    colorScheme: const ColorScheme.dark(
      primary: accent,
      surface: background,
      onSurface: foreground,
      onPrimary: background,
      error: error,
    ),
    dividerColor: line,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: foreground,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: font,
        fontSize: 28,
        height: 1.3,
        fontWeight: FontWeight.w500,
        color: foreground,
        letterSpacing: -.8,
      ),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: accent,
      textColor: foreground,
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      minVerticalPadding: 12,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: hairline),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: panel,
      modalBackgroundColor: panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: foreground,
        foregroundColor: background,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(
          fontFamily: font,
          fontWeight: FontWeight.w500,
          fontSize: 14,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: foreground,
        side: const BorderSide(color: line),
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(
          fontFamily: font,
          fontWeight: FontWeight.w500,
          fontSize: 14,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: panel,
      hintStyle: const TextStyle(color: secondary, fontSize: 14),
      contentPadding: const EdgeInsets.all(14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: hairline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: hairline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: accent),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: notice,
      contentTextStyle: TextStyle(fontFamily: font, color: foreground),
      behavior: SnackBarBehavior.floating,
    ),
    textTheme: const TextTheme(
      bodyMedium: TextStyle(fontSize: 14, height: 1.5, color: foreground),
      bodySmall: TextStyle(fontSize: 13, height: 1.7, color: secondary),
    ),
    splashFactory: NoSplash.splashFactory,
  );
}

@immutable
class KpaxSpaceLocation {
  const KpaxSpaceLocation({
    required this.id,
    required this.name,
    this.countryCode = '',
    this.subtitle = '',
    this.isAuto = false,
  });
  final String id;
  final String name;
  final String countryCode;
  final String subtitle;
  final bool isAuto;
}

@immutable
class KpaxSpaceData {
  const KpaxSpaceData({
    this.phase = KpaxSpacePhase.disconnected,
    this.primaryEnabled = true,
    this.locations = const [],
    this.selectedLocationId = 'auto',
    this.locationLabel = 'Автовыбор',
    this.activeCountry = '',
    this.refreshing = false,
    this.locationsError = '',
    this.connectionError = '',
    this.signedIn = false,
    this.profileLabel = 'Ваш профиль',
    this.profileSubtitle = 'Вход по почте',
    this.hasAccess = false,
    this.subscriptionLabel = 'Нет активной подписки',
    this.subscriptionDetail = '',
    this.priceLabel = '',
    this.autoConnect = false,
    this.autoConnectWifi = false,
    this.autoConnectMobile = false,
    this.launchAtLogin = false,
    this.rememberLastCountry = true,
    this.diagnosticsEnabled = false,
    this.notifications = false,
    this.language = 'Русский',
    this.english = false,
    this.isWindows = false,
    this.isAndroid = false,
    this.statusLabel = '',
    this.primaryLabel = '',
    this.splitSubtitle = '',
  });
  final KpaxSpacePhase phase;
  final bool primaryEnabled;
  final List<KpaxSpaceLocation> locations;
  final String selectedLocationId, locationLabel, activeCountry;
  final bool refreshing;
  final String locationsError, connectionError;
  final bool signedIn, hasAccess;
  final String profileLabel,
      profileSubtitle,
      subscriptionLabel,
      subscriptionDetail,
      priceLabel;
  final bool autoConnect,
      autoConnectWifi,
      autoConnectMobile,
      launchAtLogin,
      rememberLastCountry,
      diagnosticsEnabled,
      notifications;
  final String language;
  final bool english;
  final bool isWindows, isAndroid;
  final String statusLabel, primaryLabel, splitSubtitle;
}

@immutable
class KpaxSpaceActions {
  const KpaxSpaceActions({
    required this.onPrimary,
    required this.onSelectLocation,
    required this.onRefreshLocations,
    this.onRenew,
    this.onProfile,
    this.onTraffic,
    this.onNetwork,
    this.onDevices,
    this.onInvite,
    this.onSupport,
    this.onLogout,
    this.onAutoConnect,
    this.onAutoConnectWifi,
    this.onAutoConnectMobile,
    this.onLaunchAtLogin,
    this.onRememberLastCountry,
    this.onDiagnosticsEnabled,
    this.onNotifications,
    this.onSplitTunnel,
    this.onAlwaysOn,
    this.onLanguage,
    this.onDiagnostics,
    this.onAbout,
    this.onQuit,
  });
  final VoidCallback onPrimary, onRefreshLocations;
  final ValueChanged<String> onSelectLocation;
  final VoidCallback? onTraffic, onNetwork;
  final VoidCallback? onRenew,
      onProfile,
      onDevices,
      onInvite,
      onSupport,
      onLogout;
  final ValueChanged<bool>? onAutoConnect,
      onAutoConnectWifi,
      onAutoConnectMobile,
      onLaunchAtLogin,
      onRememberLastCountry,
      onDiagnosticsEnabled,
      onNotifications;
  final VoidCallback? onSplitTunnel,
      onAlwaysOn,
      onLanguage,
      onDiagnostics,
      onAbout,
      onQuit;
}

/// Local K-Pax shell. Settings is a subpage; the current tab is retained.
class KpaxSpaceUi extends StatefulWidget {
  const KpaxSpaceUi({
    super.key,
    required this.data,
    required this.actions,
    this.initialTab = KpaxSpaceTab.home,
    this.accountBuilder,
    this.serversBuilder,
    this.homeDetails,
    this.onOpenSettings,
    this.catalogBindings,
  });
  final KpaxSpaceData data;
  final KpaxSpaceActions actions;
  final KpaxSpaceTab initialTab;
  final WidgetBuilder? accountBuilder, serversBuilder;
  final Widget? homeDetails;
  final VoidCallback? onOpenSettings;
  /// Live labels for the 19 HTML screens (traffic, devices, version, …).
  final KpaxSpaceCatalogBindings Function(ValueChanged<KpaxSpacePageId> go)?
      catalogBindings;
  @override
  State<KpaxSpaceUi> createState() => _KpaxSpaceUiState();
}

class _KpaxSpaceUiState extends State<KpaxSpaceUi> {
  late KpaxSpaceTab tab = widget.initialTab;
  final List<KpaxSpacePageId> stack = <KpaxSpacePageId>[];

  bool get _inPage => stack.isNotEmpty;
  KpaxSpacePageId? get _page => stack.isEmpty ? null : stack.last;

  void go(KpaxSpacePageId id) {
    // Tabs clear the stack (HTML footer / names map).
    if (id == KpaxSpacePageId.home) {
      setState(() {
        stack.clear();
        tab = KpaxSpaceTab.home;
      });
      return;
    }
    if (id == KpaxSpacePageId.servers) {
      setState(() {
        stack.clear();
        tab = KpaxSpaceTab.servers;
      });
      return;
    }
    if (id == KpaxSpacePageId.account) {
      setState(() {
        stack.clear();
        tab = KpaxSpaceTab.account;
      });
      return;
    }
    // Nested screens stay in-shell — never divert to a second settings tree.
    setState(() {
      if (_page == id) return;
      stack.add(id);
    });
  }

  void _back() {
    if (stack.isEmpty) return;
    setState(() => stack.removeLast());
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: KpaxSpaceTokens.theme,
    child: Builder(
      builder: (context) => PopScope(
        canPop: !_inPage && tab == KpaxSpaceTab.home,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          if (_inPage) {
            _back();
            return;
          }
          setState(() => tab = KpaxSpaceTab.home);
        },
        child: Scaffold(
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: KpaxSpaceTokens.phoneWidth),
              child: KpaxEarthBackground(
                home: !_inPage && tab == KpaxSpaceTab.home,
                child: SafeArea(
                  child: Column(
                    children: [
                      _header(),
                      Expanded(child: _body()),
                      // HTML keeps the 3-tab footer on every screen.
                      KpaxSpaceBottomNav(
                        tab: tab,
                        english: widget.data.english,
                        // While a nested page is open, do not fake an active tab.
                        highlightTab: !_inPage,
                        onChanged: (value) => setState(() {
                          stack.clear();
                          tab = value;
                        }),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  KpaxSpaceCatalogBindings get _bindings =>
      widget.catalogBindings?.call(go) ??
      KpaxSpaceCatalogBindings(
        data: widget.data,
        actions: widget.actions,
        go: go,
      );

  Widget _body() {
    final page = _page;
    if (page != null) {
      return KpaxSpaceCatalogPage(id: page, bindings: _bindings);
    }
    // Keep tab roots in an IndexedStack so optional builders keep form state.
    return IndexedStack(
      index: tab.index,
      children: [
        KpaxSpaceCatalogPage(
          id: KpaxSpacePageId.home,
          bindings: _bindings,
          leading: _homePowerChrome(),
        ),
        widget.serversBuilder?.call(context) ??
            KpaxSpaceCatalogPage(
              id: KpaxSpacePageId.servers,
              bindings: _bindings,
            ),
        widget.accountBuilder?.call(context) ??
            KpaxSpaceCatalogPage(
              id: KpaxSpacePageId.account,
              bindings: _bindings,
            ),
      ],
    );
  }

  /// HTML home injects `.status` + `.power` + `.center` above `screens.home` rows.
  Widget _homePowerChrome() {
    final s = status;
    final statusText =
        widget.data.statusLabel.isNotEmpty ? widget.data.statusLabel : s.$1;
    final caption = widget.data.english
        ? (widget.data.phase == KpaxSpacePhase.connected
              ? 'Connection protected'
              : widget.data.phase == KpaxSpacePhase.connecting
                  ? 'Establishing connection'
                  : 'Tap to connect')
        : s.$2;
    final cta = widget.data.primaryLabel.isNotEmpty
        ? widget.data.primaryLabel
        : s.$3;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _StatusDot(
                color: s.$4,
                pulse: widget.data.phase == KpaxSpacePhase.connected,
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  statusText,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 26,
                    height: 1.2,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -.5,
                  ),
                ),
              ),
            ],
          ),
        ),
        Text(
          caption,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: KpaxSpaceTokens.secondary,
            fontSize: 13,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 8),
        KpaxSpacePower(
          connected: widget.data.phase == KpaxSpacePhase.connected,
          busy: widget.data.phase == KpaxSpacePhase.connecting ||
              widget.data.phase == KpaxSpacePhase.disconnecting,
          label: cta,
          onPressed: primary,
        ),
        TextButton(
          onPressed: primary,
          style: TextButton.styleFrom(
            foregroundColor: KpaxSpaceTokens.foreground,
            padding: const EdgeInsets.symmetric(vertical: 4),
          ),
          child: Text(
            cta,
            style: const TextStyle(fontSize: 13, height: 1.5),
          ),
        ),
        if (widget.homeDetails != null) ...[
          const SizedBox(height: 8),
          widget.homeDetails!,
        ],
      ],
    );
  }

  double get pad => 24;
  Widget _header() => Padding(
    // HTML: header{padding:23px 24px 12px}
    padding: const EdgeInsets.fromLTRB(24, 23, 24, 12),
    child: Row(
      children: [
        if (_inPage)
          SizedBox(
            width: 40,
            height: 40,
            child: IconButton(
              tooltip: 'Назад',
              padding: EdgeInsets.zero,
              onPressed: _back,
              icon: KpaxSpaceIcons.back(),
            ),
          ),
        Expanded(
          // HTML header is always the brand wordmark.
          child: Text(
            'K-Pax',
            style: const TextStyle(
              fontSize: 24,
              height: 1.25,
              fontWeight: FontWeight.w500,
              letterSpacing: -.7,
            ),
          ),
        ),
        if (!_inPage)
          SizedBox(
            width: 40,
            height: 40,
            child: IconButton(
              tooltip: widget.data.english ? 'Settings' : 'Настройки',
              padding: EdgeInsets.zero,
              onPressed: () => go(KpaxSpacePageId.settings),
              icon: KpaxSpaceIcons.menu(),
            ),
          ),
      ],
    ),
  );

  (String, String, String, Color) get status => switch (widget.data.phase) {
    // Status / caption / CTA / status-dot — match HTML drawPower() copy + colors.
    KpaxSpacePhase.disconnected => (
      'Не подключено',
      'Нажмите, чтобы подключиться',
      'Подключить',
      KpaxSpaceTokens.idleDot,
    ),
    KpaxSpacePhase.connecting => (
      'Подключение…',
      'Устанавливаем соединение',
      'Отменить',
      KpaxSpaceTokens.pending,
    ),
    KpaxSpacePhase.connected => (
      'Подключено',
      'Соединение защищено',
      'Отключить',
      KpaxSpaceTokens.accent,
    ),
    KpaxSpacePhase.disconnecting => (
      'Отключение…',
      'Завершаем соединение',
      'Отключаемся…',
      KpaxSpaceTokens.pending,
    ),
    KpaxSpacePhase.error => (
      'Не удалось подключиться',
      widget.data.connectionError.isEmpty
          ? 'Попробуйте другой сервер'
          : widget.data.connectionError,
      'Повторить',
      KpaxSpaceTokens.error,
    ),
    KpaxSpacePhase.expired => (
      'Доступ закончился',
      'Продлите подписку',
      'Продлить доступ',
      KpaxSpaceTokens.pending,
    ),
  };

  VoidCallback? get primary =>
      !widget.data.primaryEnabled ||
          widget.data.phase == KpaxSpacePhase.disconnecting
      ? null
      : widget.data.phase == KpaxSpacePhase.expired
      ? widget.actions.onRenew
      : widget.actions.onPrimary;
}

class KpaxSpaceRow extends StatelessWidget {
  const KpaxSpaceRow({
    super.key,
    required this.title,
    this.subtitle = '',
    this.icon,
    this.leading,
    this.trailing,
    this.onTap,
    this.tinted = false,
    this.showChevron,
  });
  final String title, subtitle;
  final IconData? icon;
  final Widget? leading, trailing;
  final VoidCallback? onTap;
  /// Home route rows use translucent fill like HTML `.home .row`.
  final bool tinted;
  /// Defaults to chevron only when [onTap] is set and [trailing] is null.
  final bool? showChevron;
  @override
  Widget build(BuildContext context) {
    final chevron = showChevron ?? (onTap != null && trailing == null);
    return Material(
      color: tinted ? const Color(0x6005080C) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 62),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: KpaxSpaceTokens.hairline),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                children: [
                  if (leading != null || icon != null) ...[
                    leading ??
                        Icon(
                          icon,
                          size: 26,
                          color: KpaxSpaceTokens.foreground,
                        ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            height: 1.5,
                            color: KpaxSpaceTokens.foreground,
                          ),
                        ),
                        if (subtitle.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              subtitle,
                              style: const TextStyle(
                                fontSize: 11,
                                color: KpaxSpaceTokens.secondary,
                                height: 1.7,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 10),
                    trailing!,
                  ] else if (chevron) ...[
                    const SizedBox(width: 10),
                    KpaxSpaceIcons.arrowNe(size: 15),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class KpaxSpaceButton extends StatelessWidget {
  const KpaxSpaceButton({super.key, required this.label, this.onPressed});
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        foregroundColor: const Color(0xFF0B0E11),
        backgroundColor: KpaxSpaceTokens.foreground,
        disabledBackgroundColor: const Color(0xFF434B52),
        disabledForegroundColor: KpaxSpaceTokens.secondary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
      ),
    ),
  );
}

class KpaxSpaceOutlineButton extends StatelessWidget {
  const KpaxSpaceOutlineButton({super.key, required this.label, this.onPressed});
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        foregroundColor: KpaxSpaceTokens.foreground,
        side: const BorderSide(color: Color(0xFF3B444D)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
      ),
    ),
  );
}

class KpaxSpacePower extends StatelessWidget {
  const KpaxSpacePower({
    super.key,
    required this.connected,
    required this.busy,
    required this.label,
    this.onPressed,
  });
  final bool connected, busy;
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    enabled: onPressed != null,
    // HTML `.power-area` is 174×174 with a 153px face — match Orbit render.
    child: SizedBox(
      width: 174,
      height: 174,
      child: _OrbitRing(
        connected: connected,
        busy: busy,
        child: Center(
          child: SizedBox(
            width: 153,
            height: 153,
            child: Material(
              color: const Color(0xB0050A0E),
              shape: CircleBorder(
                side: BorderSide(
                  color: connected
                      ? KpaxSpaceTokens.accent.withValues(alpha: 0.45)
                      : const Color(0x6073808C),
                ),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onPressed,
                excludeFromSemantics: true,
                child: Center(
                  child: busy && !MediaQuery.disableAnimationsOf(context)
                      ? const SizedBox(
                          width: 34,
                          height: 34,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            color: KpaxSpaceTokens.accent,
                          ),
                        )
                      : KpaxSpaceIcons.power(size: 40, stroke: 1.8),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _OrbitRing extends StatefulWidget {
  const _OrbitRing({
    required this.connected,
    required this.busy,
    required this.child,
  });
  final bool connected, busy;
  final Widget child;
  @override
  State<_OrbitRing> createState() => _OrbitRingState();
}

class _OrbitRingState extends State<_OrbitRing>
    with SingleTickerProviderStateMixin {
  late final orbit = AnimationController(vsync: this);
  void sync() {
    final animate =
        (widget.connected || widget.busy) &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.of(context);
    // Connected: faster “fire” pulse; busy: ring sweep.
    final period = Duration(milliseconds: widget.busy ? 1500 : 2400);
    if (animate && (!orbit.isAnimating || orbit.duration != period)) {
      orbit.duration = period;
      orbit.repeat();
    }
    if (!animate) {
      orbit.stop();
      orbit.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sync();
  }

  @override
  void didUpdateWidget(_OrbitRing old) {
    super.didUpdateWidget(old);
    sync();
  }

  @override
  void dispose() {
    orbit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _PowerPainter(widget.connected, widget.busy, orbit),
    child: widget.child,
  );
}

class _PowerPainter extends CustomPainter {
  _PowerPainter(this.connected, this.busy, this.orbit) : super(repaint: orbit);
  final Animation<double> orbit;
  final bool connected, busy;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    // HTML power-rings sit just outside the 153px face inside 174px area.
    const outer = 86.0;
    const mid = 80.0;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = const Color(0xFF707D87);
    canvas.drawCircle(c, outer, p);
    canvas.drawCircle(c, mid, p..color = const Color(0xFF3B444D));
    if (connected) {
      final phase = orbit.value * 2 * math.pi;
      // Same accent color, rhythmic “fire” pulse on the existing glow.
      final ember =
          0.55 * math.sin(phase) +
          0.30 * math.sin(phase * 2.2) +
          0.15 * math.sin(phase * 3.7);
      final pulse = (ember + 1) * 0.5; // 0..1
      final glow = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10 + 6 * pulse
        ..color = KpaxSpaceTokens.accent.withValues(alpha: 0.18 + 0.22 * pulse)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 + 6 * pulse);
      canvas.drawCircle(c, outer, glow);
      final halo = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 + 3 * pulse
        ..color = KpaxSpaceTokens.accent.withValues(alpha: 0.45 + 0.35 * pulse)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      canvas.drawCircle(c, outer - 1, halo);
      canvas.drawCircle(
        c,
        outer,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = KpaxSpaceTokens.accent.withValues(alpha: 0.75 + 0.2 * pulse),
      );
    }
    if (connected || busy) {
      final angle = orbit.value * 2 * math.pi - math.pi / 2;
      final point = c + Offset(math.cos(angle), math.sin(angle)) * outer;
      canvas.drawCircle(
        point,
        4,
        Paint()
          ..color = KpaxSpaceTokens.accent.withValues(alpha: .48)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawCircle(point, 1.8, Paint()..color = KpaxSpaceTokens.accent);
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: outer),
        angle - math.pi * .45,
        math.pi * .45,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 1.6
          ..color = KpaxSpaceTokens.accent,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PowerPainter old) =>
      old.connected != connected || old.busy != busy;
}

class _StatusDot extends StatefulWidget {
  const _StatusDot({required this.color, required this.pulse});
  final Color color;
  final bool pulse;
  @override
  State<_StatusDot> createState() => _StatusDotState();
}

class _StatusDotState extends State<_StatusDot>
    with SingleTickerProviderStateMixin {
  late final pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  void sync() {
    final on =
        widget.pulse &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.of(context);
    if (on && !pulse.isAnimating) pulse.repeat(reverse: true);
    if (!on) {
      pulse.stop();
      pulse.value = 0.6;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sync();
  }

  @override
  void didUpdateWidget(_StatusDot old) {
    super.didUpdateWidget(old);
    sync();
  }

  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: pulse,
        builder: (context, _) {
          final t = widget.pulse ? pulse.value : 1.0;
          return Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: widget.color.withValues(alpha: 0.55 + 0.45 * t),
              shape: BoxShape.circle,
              boxShadow: widget.pulse
                  ? [
                      BoxShadow(
                        color: widget.color.withValues(alpha: 0.25 + 0.35 * t),
                        blurRadius: 4 + 4 * t,
                      ),
                    ]
                  : null,
            ),
          );
        },
      );
}

class KpaxSpaceBottomNav extends StatelessWidget {
  const KpaxSpaceBottomNav({
    super.key,
    required this.tab,
    required this.onChanged,
    this.english = false,
    this.highlightTab = true,
  });
  final KpaxSpaceTab tab;
  final bool english;
  final bool highlightTab;
  final ValueChanged<KpaxSpaceTab> onChanged;
  @override
  Widget build(BuildContext context) => Container(
    // HTML: footer{border-top:#29343f; background:#05080ccc; padding:14px 8px 20px}
    decoration: const BoxDecoration(
      color: Color(0xCC05080C),
      border: Border(top: BorderSide(color: KpaxSpaceTokens.hairline)),
    ),
    padding: const EdgeInsets.fromLTRB(8, 14, 8, 20),
    child: Row(
      children: [
        for (final item in [
          (
            KpaxSpaceTab.home,
            english ? 'Home' : 'Главная',
            (Color c) => KpaxSpaceIcons.home(size: 28, color: c),
          ),
          (
            KpaxSpaceTab.servers,
            english ? 'Servers' : 'Серверы',
            (Color c) => KpaxSpaceIcons.servers(size: 28, color: c),
          ),
          (
            KpaxSpaceTab.account,
            english ? 'Account' : 'Аккаунт',
            (Color c) => KpaxSpaceIcons.account(size: 28, color: c),
          ),
        ])
          Expanded(
            child: Semantics(
              selected: highlightTab && tab == item.$1,
              button: true,
              label: item.$2,
              child: InkWell(
                onTap: () => onChanged(item.$1),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    item.$3(
                      highlightTab && tab == item.$1
                          ? KpaxSpaceTokens.accent
                          : KpaxSpaceTokens.secondary,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.$2,
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.4,
                        fontWeight: FontWeight.w400,
                        color: highlightTab && tab == item.$1
                            ? KpaxSpaceTokens.accent
                            : KpaxSpaceTokens.secondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class KpaxEarthBackground extends StatelessWidget {
  const KpaxEarthBackground({
    super.key,
    required this.child,
    this.home = false,
  });
  final Widget child;
  final bool home;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // HTML `.phone:before` / `.phone.home:before` earth layer.
      final earthHeight = box.maxHeight * (home ? 0.80 : 0.52);
      return Stack(
        children: [
          const Positioned.fill(
            child: ColoredBox(color: KpaxSpaceTokens.background),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: earthHeight,
            child: Opacity(
              opacity: home ? 1.0 : 0.65,
              child: Image.asset(
                KpaxSpaceTokens.earth,
                fit: BoxFit.fitHeight,
                alignment: Alignment.bottomCenter,
                errorBuilder: (_, error, stack) =>
                    const ColoredBox(color: KpaxSpaceTokens.background),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: home
                      ? const [
                          Color(0xDD05080C),
                          Color(0x4405080C),
                          Color(0x9905080C),
                        ]
                      : const [
                          Color(0xEE05080C),
                          Color(0xC905080C),
                          Color(0x7005080C),
                          Color(0xB005080C),
                        ],
                  stops: home ? const [0, .60, 1] : const [0, .55, .80, 1],
                ),
              ),
            ),
          ),
          Positioned.fill(child: child),
        ],
      );
    },
  );
}

class KpaxSpaceFlag extends StatelessWidget {
  const KpaxSpaceFlag({super.key, required this.code});
  final String code;
  @override
  Widget build(BuildContext context) {
    // HTML `.flag` + `.f1` DE / `.f2` FI / `.f3` PL sample flags.
    final colors = switch (code.toUpperCase()) {
      'RU' => const [Colors.white, Color(0xFF0039A6), Color(0xFFD52B1E)],
      'DE' => const [Color(0xFF161616), Color(0xFFCF3039), Color(0xFFFFCA48)],
      'PL' => const [Colors.white, Color(0xFFD33851)],
      'BG' => const [Colors.white, Color(0xFF3C9D7A), Color(0xFFD33851)],
      _ => null,
    };
    Widget flag;
    if (code.toUpperCase() == 'FI') {
      flag = SizedBox(
        width: 28,
        height: 20,
        child: Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: Colors.white)),
            const Positioned(
              left: 8,
              top: 0,
              bottom: 0,
              width: 5,
              child: ColoredBox(color: Color(0xFF164884)),
            ),
            const Positioned(
              top: 8,
              left: 0,
              right: 0,
              height: 5,
              child: ColoredBox(color: Color(0xFF164884)),
            ),
          ],
        ),
      );
    } else if (colors == null) {
      final iso = code.trim().toUpperCase();
      if (!RegExp(r'^[A-Z]{2}$').hasMatch(iso)) {
        return KpaxSpaceIcons.autoSelect(size: 22);
      }
      return Text(
        String.fromCharCodes(iso.codeUnits.map((c) => 0x1F1E6 + c - 65)),
        style: const TextStyle(fontSize: 24),
      );
    } else {
      flag = SizedBox(
        width: 28,
        height: 20,
        child: Column(
          children: [
            for (final color in colors)
              Expanded(
                child: ColoredBox(color: color, child: const SizedBox.expand()),
              ),
          ],
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0x26FFFFFF)),
        ),
        child: flag,
      ),
    );
  }
}
