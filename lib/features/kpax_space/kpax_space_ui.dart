import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:pulse_vpn/features/kpax_space/kpax_space_catalog.dart';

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
  static const background = Color(0xFF05080C);
  static const foreground = Color(0xFFF2F0E8);
  static const secondary = Color(0xFF969BA3);
  static const muted = Color(0xFF657380);
  static const line = Color(0xFF3B444D);
  static const accent = Color(0xFF9CE7ED);
  static const error = Color(0xFFE7A0A0);
  static const pending = Color(0xFFC9C2A5);
  static const font = 'KpaxManrope';
  static const earth = 'assets/kpax_space/earth-horizon.jpg';
  static const page = 24.0;
  static const tap = 48.0;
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
      backgroundColor: const Color(0xFF0B1119),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: line),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Color(0xFF0B1119),
      modalBackgroundColor: Color(0xFF0B1119),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: foreground,
        foregroundColor: background,
        minimumSize: const Size(48, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
          fontFamily: font,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: foreground,
        side: const BorderSide(color: line),
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF0B1119),
      hintStyle: const TextStyle(color: secondary),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: accent),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Color(0xFF101923),
      contentTextStyle: TextStyle(fontFamily: font, color: foreground),
      behavior: SnackBarBehavior.floating,
    ),
    textTheme: const TextTheme(
      bodyMedium: TextStyle(fontSize: 16, height: 1.5, color: foreground),
      bodySmall: TextStyle(fontSize: 13, height: 1.5, color: secondary),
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
    if (widget.onOpenSettings != null && id == KpaxSpacePageId.settings) {
      widget.onOpenSettings!();
      return;
    }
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
              constraints: const BoxConstraints(maxWidth: 390),
              child: KpaxEarthBackground(
                home: !_inPage && tab == KpaxSpaceTab.home,
                child: SafeArea(
                  child: Column(
                    children: [
                      _header(),
                      Expanded(child: _body()),
                      if (!_inPage)
                        KpaxSpaceBottomNav(
                          tab: tab,
                          english: widget.data.english,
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

  Widget _body() {
    final page = _page;
    if (page == null) {
      return IndexedStack(
        index: tab.index,
        children: [
          _home(),
          widget.serversBuilder?.call(context) ?? _servers(),
          widget.accountBuilder?.call(context) ?? _account(),
        ],
      );
    }
    if (page == KpaxSpacePageId.settings) return _settings();
    final bindings =
        widget.catalogBindings?.call(go) ??
        KpaxSpaceCatalogBindings(
          data: widget.data,
          actions: widget.actions,
          go: go,
        );
    return KpaxSpaceCatalogPage(id: page, bindings: bindings);
  }

  double get pad => MediaQuery.sizeOf(context).width < 360 ? 20 : 24;
  Widget _header() => Padding(
    padding: EdgeInsets.fromLTRB(pad, 23, pad, 12),
    child: Row(
      children: [
        if (_inPage)
          IconButton(
            tooltip: 'Назад',
            onPressed: _back,
            icon: const Icon(Icons.arrow_back, size: 25),
          ),
        Expanded(
          child: Text(
            _inPage
                ? (_page!.title(widget.data.english))
                : 'K-Pax',
            style: const TextStyle(
              fontSize: 24,
              height: 1.25,
              fontWeight: FontWeight.w500,
              letterSpacing: -.7,
            ),
          ),
        ),
        if (!_inPage)
          IconButton(
            tooltip: widget.data.english ? 'Settings' : 'Настройки',
            onPressed: () => go(KpaxSpacePageId.settings),
            icon: const Icon(Icons.tune_outlined, size: 23),
          ),
      ],
    ),
  );

  (String, String, String, Color) get status => switch (widget.data.phase) {
    KpaxSpacePhase.disconnected => (
      'Не подключено',
      'Нажмите, чтобы подключиться',
      'Подключить',
      KpaxSpaceTokens.muted,
    ),
    KpaxSpacePhase.connecting => (
      'Подключаемся…',
      'Устанавливаем соединение',
      'Отменить',
      KpaxSpaceTokens.pending,
    ),
    KpaxSpacePhase.connected => (
      'Соединение защищено',
      'Трафик идёт через выбранный сервер',
      'Отключить',
      KpaxSpaceTokens.accent,
    ),
    KpaxSpacePhase.disconnecting => (
      'Отключаемся…',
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

  Widget _home() => LayoutBuilder(
    builder: (context, box) {
      final s = status;
      final top = (box.maxHeight * .08).clamp(18.0, 46.0);
      return SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: pad),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  children: [
                    SizedBox(height: top),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: s.$4,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            widget.data.statusLabel.isNotEmpty
                                ? widget.data.statusLabel
                                : s.$1,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 26,
                              height: 1.3,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -.8,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.data.english
                          ? (widget.data.phase == KpaxSpacePhase.connected
                                ? 'Connection secured'
                                : 'Secure connection for your devices')
                          : s.$2,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: KpaxSpaceTokens.secondary,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                    SizedBox(height: (box.maxHeight * .05).clamp(20.0, 36.0)),
                    KpaxSpacePower(
                      connected: widget.data.phase == KpaxSpacePhase.connected,
                      busy:
                          widget.data.phase == KpaxSpacePhase.connecting ||
                          widget.data.phase == KpaxSpacePhase.disconnecting,
                      label: widget.data.primaryLabel.isNotEmpty
                          ? widget.data.primaryLabel
                          : s.$3,
                      onPressed: primary,
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: primary,
                      child: Text(
                        widget.data.primaryLabel.isNotEmpty
                            ? widget.data.primaryLabel
                            : s.$3,
                        style: const TextStyle(
                          color: KpaxSpaceTokens.foreground,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
                Column(
                  children: [
                    if (widget.homeDetails != null) widget.homeDetails!,
                    const SizedBox(height: 38),
                    const Divider(height: 1),
                    KpaxSpaceRow(
                      icon: Icons.public_outlined,
                      title: widget.data.locationLabel,
                      subtitle: widget.data.activeCountry,
                      onTap: () => go(KpaxSpacePageId.servers),
                    ),
                    const Divider(height: 1),
                    KpaxSpaceRow(
                      title: widget.data.subscriptionLabel,
                      subtitle: widget.data.english
                          ? 'Details in your account'
                          : 'Срок и условия — в аккаунте',
                      onTap: () => go(KpaxSpacePageId.account),
                    ),
                    const Divider(height: 1),
                    KpaxSpaceRow(
                      title: widget.data.english
                          ? 'Connection settings'
                          : 'Параметры соединения',
                      subtitle: widget.data.english
                          ? 'Protocol · DNS · protection'
                          : 'Протокол · DNS · защита',
                      onTap: () => go(KpaxSpacePageId.pro),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _servers() => ListView(
    padding: EdgeInsets.fromLTRB(pad, 22, pad, 28),
    children: [
      _Title(widget.data.english ? 'Servers' : 'Серверы'),
      const SizedBox(height: 8),
      const Text(
        'Выбор маршрута',
        style: TextStyle(color: KpaxSpaceTokens.secondary, fontSize: 15),
      ),
      const SizedBox(height: 26),
      if (widget.data.locations.isEmpty && !widget.data.refreshing)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Text(
            widget.data.locationsError.isEmpty
                ? 'Список серверов пуст'
                : widget.data.locationsError,
            style: const TextStyle(color: KpaxSpaceTokens.secondary),
          ),
        ),
      for (final location in widget.data.locations) ...[
        const Divider(height: 1),
        KpaxSpaceRow(
          leading: location.isAuto
              ? const Icon(
                  Icons.public_outlined,
                  color: KpaxSpaceTokens.accent,
                  size: 28,
                )
              : KpaxSpaceFlag(code: location.countryCode),
          title: location.name,
          subtitle: location.subtitle,
          trailing: Icon(
            widget.data.selectedLocationId == location.id
                ? Icons.radio_button_checked
                : Icons.radio_button_unchecked,
            color: widget.data.selectedLocationId == location.id
                ? KpaxSpaceTokens.accent
                : KpaxSpaceTokens.foreground,
            size: 23,
          ),
          onTap: widget.data.refreshing
              ? null
              : () => widget.actions.onSelectLocation(location.id),
        ),
      ],
      const Divider(height: 1),
      if (widget.data.locations.isNotEmpty && widget.data.locationsError.isNotEmpty)
        Text(widget.data.locationsError, style: const TextStyle(color: KpaxSpaceTokens.error)),
      const SizedBox(height: 10),
      KpaxSpaceButton(
        label: widget.data.refreshing
            ? '…'
            : (widget.data.english ? 'Refresh list' : 'Обновить список'),
        onPressed: widget.data.refreshing
            ? null
            : widget.actions.onRefreshLocations,
      ),
      Text(
        widget.data.english
            ? 'Countries here come from your subscription. Latency and selection use the live controller.'
            : 'Страны здесь — из вашей подписки. Список и задержки приходят из контроллера.',
        style: const TextStyle(
          color: KpaxSpaceTokens.secondary,
          fontSize: 12,
          height: 1.85,
        ),
      ),
    ],
  );

  Widget _account() {
    String tr(String ru, String en) => widget.data.english ? en : ru;
    final actions = widget.actions;
    final rows = <(String, String, VoidCallback?)>[
      (
        tr('Вход и подписки', 'Sign-in and subscriptions'),
        tr(
          'Почта · Telegram · ссылка подписки',
          'Email · Telegram · subscription link',
        ),
        () => go(KpaxSpacePageId.login),
      ),
      (
        tr('Устройства', 'Devices'),
        tr(
          'Управление активными устройствами',
          'Manage active devices',
        ),
        () => go(KpaxSpacePageId.devices),
      ),
      (
        tr('Продлить подписку', 'Renew subscription'),
        tr('Тариф K-Pax', 'K-Pax plan'),
        () => go(KpaxSpacePageId.paywall),
      ),
      (
        tr('Пригласить друга', 'Invite a friend'),
        tr('Реферальная ссылка', 'Referral link'),
        () => go(KpaxSpacePageId.invite),
      ),
      (
        tr('Статистика', 'Statistics'),
        tr('Сессия и объём трафика', 'Session and traffic'),
        () => go(KpaxSpacePageId.traffic),
      ),
      (
        tr('Поддержка', 'Support'),
        tr('Связаться с поддержкой', 'Contact support'),
        () => go(KpaxSpacePageId.support),
      ),
      (
        tr('Настройки', 'Settings'),
        tr('Параметры приложения', 'Application preferences'),
        () => go(KpaxSpacePageId.settings),
      ),
    ];
    return ListView(padding: EdgeInsets.fromLTRB(pad, 12, pad, 24), children: [
      _Title(tr('Аккаунт', 'Account')),
      Text(
        tr('Доступ и управление', 'Access and management'),
        style: const TextStyle(
          color: KpaxSpaceTokens.secondary,
          fontSize: 15,
          height: 1.5,
        ),
      ),
      const SizedBox(height: 20),
      const Text(
        'K-Pax',
        style: TextStyle(
          fontSize: 40,
          fontWeight: FontWeight.w500,
          letterSpacing: -1,
        ),
      ),
      Text(
        tr('Ваш аккаунт', 'Your account'),
        style: const TextStyle(
          color: KpaxSpaceTokens.secondary,
          height: 2.5,
        ),
      ),
      const SizedBox(height: 8),
      for (final row in rows) ...[
        const Divider(height: 1),
        KpaxSpaceRow(title: row.$1, subtitle: row.$2, onTap: row.$3),
      ],
      const Divider(height: 1),
      if (widget.data.signedIn) ...[
        const SizedBox(height: 10),
        KpaxSpaceButton(
          label: tr('Выйти из аккаунта', 'Sign out'),
          onPressed: actions.onLogout,
        ),
      ],
    ]);
  }

  Widget _settings() {
    final d = widget.data;
    final a = widget.actions;
    String tr(String ru, String en) => d.english ? en : ru;
    return ListView(
      padding: EdgeInsets.fromLTRB(pad, 12, pad, 28),
      children: [
        _Title(tr('Настройки', 'Settings')),
        Text(
          tr('Все параметры на своих местах', 'Every control stays in place'),
          style: const TextStyle(
            color: KpaxSpaceTokens.secondary,
            fontSize: 15,
            height: 1.5,
          ),
        ),
        _Group(tr('АККАУНТ', 'ACCOUNT')),
        const Divider(height: 1),
        KpaxSpaceRow(
          title: tr('Подписка', 'Subscription'),
          onTap: () => go(KpaxSpacePageId.paywall),
        ),
        const Divider(height: 1),
        KpaxSpaceRow(
          title: tr('Аккаунт', 'Account'),
          onTap: () => go(KpaxSpacePageId.account),
        ),
        if (a.onNotifications != null) ...[
          const Divider(height: 1),
          _switchRow(
            tr('Подсказки в приложении', 'In-app tips'),
            d.notifications,
            a.onNotifications!,
          ),
        ],
        _Group(tr('ПОДКЛЮЧЕНИЕ', 'CONNECTION')),
        if (a.onAutoConnect != null) ...[
          const Divider(height: 1),
          _switchRow(
            tr('Автоподключение при запуске', 'Connect on launch'),
            d.autoConnect,
            a.onAutoConnect!,
          ),
        ],
        if (d.isAndroid && a.onAutoConnectWifi != null) ...[
          const Divider(height: 1),
          _switchRow(
            tr('Автоподключение по Wi-Fi', 'Connect on Wi-Fi'),
            d.autoConnectWifi,
            a.onAutoConnectWifi!,
          ),
        ],
        if (d.isAndroid && a.onAutoConnectMobile != null) ...[
          const Divider(height: 1),
          _switchRow(
            tr(
              'Автоподключение по мобильной сети',
              'Connect on mobile data',
            ),
            d.autoConnectMobile,
            a.onAutoConnectMobile!,
          ),
        ],
        if (d.isWindows && a.onLaunchAtLogin != null) ...[
          const Divider(height: 1),
          _switchRow(
            tr('Запускать с Windows', 'Launch with Windows'),
            d.launchAtLogin,
            a.onLaunchAtLogin!,
          ),
        ],
        if (a.onRememberLastCountry != null) ...[
          const Divider(height: 1),
          _switchRow(
            tr('Запоминать последнюю страну', 'Remember last country'),
            d.rememberLastCountry,
            a.onRememberLastCountry!,
          ),
        ],
        if (a.onDiagnosticsEnabled != null) ...[
          const Divider(height: 1),
          _switchRow(
            tr('Диагностика соединения', 'Connection diagnostics'),
            d.diagnosticsEnabled,
            a.onDiagnosticsEnabled!,
          ),
        ],
        if (a.onSplitTunnel != null) ...[
          const Divider(height: 1),
          KpaxSpaceRow(
            title: tr('Раздельное туннелирование', 'Split tunneling'),
            subtitle: d.splitSubtitle.isEmpty
                ? tr(
                    'Приложения и режим маршрутизации',
                    'Apps and routing mode',
                  )
                : d.splitSubtitle,
            onTap: () => go(KpaxSpacePageId.split),
          ),
        ],
        if (d.isAndroid && a.onAlwaysOn != null) ...[
          const Divider(height: 1),
          KpaxSpaceRow(
            title: 'Always-on VPN',
            subtitle: tr(
              'Системные настройки Android',
              'Android system VPN settings',
            ),
            onTap: () => go(KpaxSpacePageId.always),
          ),
        ],
        _Group(tr('РАСШИРЕННЫЕ', 'ADVANCED')),
        const Divider(height: 1),
        KpaxSpaceRow(
          title: tr('Параметры соединения', 'Connection settings'),
          subtitle: tr(
            'Протокол · DNS · IPv6 · переподключение',
            'Protocol · DNS · IPv6 · reconnect',
          ),
          onTap: () => go(KpaxSpacePageId.pro),
        ),
        _Group(tr('ПРИЛОЖЕНИЕ', 'APPLICATION')),
        if (a.onLanguage != null) ...[
          const Divider(height: 1),
          KpaxSpaceRow(
            title: tr('Язык', 'Language'),
            subtitle: d.language,
            onTap: a.onLanguage,
          ),
        ],
        const Divider(height: 1),
        KpaxSpaceRow(
          title: tr('О приложении', 'About'),
          onTap: () => go(KpaxSpacePageId.about),
        ),
        if (d.isWindows && a.onQuit != null) ...[
          const SizedBox(height: 10),
          KpaxSpaceOutlineButton(
            label: tr('Завершить работу', 'Quit'),
            onPressed: a.onQuit,
          ),
        ],
        const SizedBox(height: 18),
        Text(
          tr(
            'Доступность настроек зависит от платформы',
            'Available settings depend on the platform',
          ),
          style: const TextStyle(
            fontSize: 12,
            height: 1.85,
            color: KpaxSpaceTokens.secondary,
          ),
        ),
      ],
    );
  }

  Widget _switchRow(String title, bool value, ValueChanged<bool> callback) =>
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 62),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    height: 1.5,
                  ),
                ),
              ),
              Switch(
                value: value,
                onChanged: callback,
                activeThumbColor: KpaxSpaceTokens.foreground,
                activeTrackColor: const Color(0xFF51747A),
                inactiveTrackColor: const Color(0xFF30373D),
              ),
            ],
          ),
        ),
      );
}

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 28,
      height: 1.3,
      fontWeight: FontWeight.w500,
      letterSpacing: -.8,
    ),
  );
}

class _Group extends StatelessWidget {
  const _Group(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 13),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 10,
        height: 1.5,
        color: KpaxSpaceTokens.secondary,
        fontWeight: FontWeight.w500,
        letterSpacing: 1.8,
      ),
    ),
  );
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
  });
  final String title, subtitle;
  final IconData? icon;
  final Widget? leading, trailing;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 62),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            if (leading != null || icon != null) ...[
              leading ??
                  Icon(icon, size: 26, color: KpaxSpaceTokens.foreground),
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
                    ),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: KpaxSpaceTokens.secondary,
                        height: 1.7,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            trailing ?? const Text('↗', style: TextStyle(fontSize: 19, color: KpaxSpaceTokens.secondary)),
          ],
        ),
      ),
    ),
  );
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
    child: SizedBox(
      width: 184,
      height: 184,
      child: _OrbitRing(
        connected: connected,
        busy: busy,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Material(
            color: const Color(0xA005080C),
            shape: const CircleBorder(),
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
                    : const Icon(
                        Icons.power_settings_new_rounded,
                        size: 48,
                        color: KpaxSpaceTokens.foreground,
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
    final period = Duration(milliseconds: widget.busy ? 1500 : 7200);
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
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0xFF657380);
    canvas.drawCircle(c, 90, p);
    canvas.drawCircle(c, 80, p..color = const Color(0xFF3B444D));
    if (connected) {
      final phase = orbit.value * 2 * math.pi;
      final ember =
          .55 * math.sin(phase * 5) +
          .30 * math.sin(phase * 9) +
          .15 * math.sin(phase * 14);
      final halo = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = KpaxSpaceTokens.accent.withValues(alpha: .62 + .09 * ember)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
      canvas.drawCircle(c, 89, halo);
      canvas.drawCircle(
        c,
        90,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = KpaxSpaceTokens.accent.withValues(alpha: .88),
      );
    }
    if (connected || busy) {
      final angle = orbit.value * 2 * math.pi - math.pi / 2;
      final point = c + Offset(math.cos(angle), math.sin(angle)) * 90;
      canvas.drawCircle(
        point,
        4,
        Paint()
          ..color = KpaxSpaceTokens.accent.withValues(alpha: .48)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawCircle(point, 1.8, Paint()..color = KpaxSpaceTokens.accent);
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: 90),
        angle - math.pi * .45,
        math.pi * .45,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2
          ..color = KpaxSpaceTokens.accent,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PowerPainter old) =>
      old.connected != connected || old.busy != busy;
}

class KpaxSpaceBottomNav extends StatelessWidget {
  const KpaxSpaceBottomNav({
    super.key,
    required this.tab,
    required this.onChanged,
    this.english = false,
  });
  final KpaxSpaceTab tab;
  final bool english;
  final ValueChanged<KpaxSpaceTab> onChanged;
  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Color(0xD905080C),
      border: Border(top: BorderSide(color: KpaxSpaceTokens.line)),
    ),
    child: Row(
      children: [
        for (final item in [
          (KpaxSpaceTab.home, '⌂', (english ? 'Home' : 'Главная')),
          (KpaxSpaceTab.servers, '◎', (english ? 'Servers' : 'Серверы')),
          (KpaxSpaceTab.account, '♙', (english ? 'Account' : 'Аккаунт')),
        ])
          Expanded(
            child: Semantics(
              selected: tab == item.$1,
              button: true,
              label: item.$3,
              child: InkWell(
                onTap: () => onChanged(item.$1),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 14,
                    horizontal: 4,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.$2,
                        style: TextStyle(
                          fontSize: 21,
                          height: 1.3,
                          color: tab == item.$1
                              ? KpaxSpaceTokens.accent
                              : KpaxSpaceTokens.secondary,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item.$3,
                        style: TextStyle(
                          fontSize: 10,
                          height: 1.5,
                          fontWeight: FontWeight.w500,
                          color: tab == item.$1
                              ? KpaxSpaceTokens.accent
                              : KpaxSpaceTokens.secondary,
                        ),
                      ),
                    ],
                  ),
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
    builder: (context, box) => Stack(
      children: [
        const Positioned.fill(
          child: ColoredBox(color: KpaxSpaceTokens.background),
        ),
        const Positioned.fill(child: CustomPaint(painter: _StarsPainter())),
        Positioned(
          left: 0,
          right: 0,
          bottom: home ? box.maxHeight * .13 : 0,
          height: box.maxHeight * (home ? 0.49 : 0.29),
          child: Opacity(
            opacity: home ? 1.0 : 0.7,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.white,
                  Colors.white,
                  Colors.transparent,
                ],
                stops: [0, .16, .62, 1],
              ).createShader(bounds),
              child: Image.asset(
                KpaxSpaceTokens.earth,
                fit: BoxFit.cover,
                alignment: const Alignment(.45, 0),
                errorBuilder: (_, error, stack) =>
                    const ColoredBox(color: KpaxSpaceTokens.background),
              ),
            ),
          ),
        ),
        Positioned.fill(child: child),
      ],
    ),
  );
}

class _StarsPainter extends CustomPainter {
  const _StarsPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(2711);
    for (var i = 0; i < 95; i++) {
      final x = random.nextDouble() * size.width,
          y = random.nextDouble() * size.height;
      final opacity = .15 + random.nextDouble() * .35;
      canvas.drawCircle(
        Offset(x, y),
        i % 9 == 0 ? 0.65 : 0.35,
        Paint()..color = Color.fromRGBO(189, 210, 225, opacity),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StarsPainter old) => false;
}

class KpaxSpaceFlag extends StatelessWidget {
  const KpaxSpaceFlag({super.key, required this.code});
  final String code;
  @override
  Widget build(BuildContext context) {
    final colors = switch (code.toUpperCase()) {
      'RU' => const [Colors.white, Color(0xFF0039A6), Color(0xFFD52B1E)],
      'DE' => const [Color(0xFF17191E), Color(0xFFDC4249), Color(0xFFF1C54A)],
      'PL' => const [Color(0xFFF0F1F3), Color(0xFFD64B59)],
      'BG' => const [Color(0xFFF0F1F3), Color(0xFF3C9D7A), Color(0xFFD64B59)],
      _ => null,
    };
    if (code.toUpperCase() == 'FI') {
      return ClipRRect(borderRadius: BorderRadius.circular(4),
        child: SizedBox(
          width: 28,
          height: 20,
          child: Stack(
            children: [
              const Positioned.fill(
                child: ColoredBox(color: Color(0xFFF0F1F3)),
              ),
              Positioned(
                left: 8,
                top: 0,
                bottom: 0,
                width: 5,
                child: const ColoredBox(color: Color(0xFF28589F)),
              ),
              Positioned(
                top: 8,
                left: 0,
                right: 0,
                height: 5,
                child: const ColoredBox(color: Color(0xFF28589F)),
              ),
            ],
          ),
        ),
      );
    }
    if (colors == null) {
      final iso = code.trim().toUpperCase();
      if (!RegExp(r'^[A-Z]{2}$').hasMatch(iso))
        return const Icon(Icons.public_outlined, size: 28);
      return Text(
        String.fromCharCodes(iso.codeUnits.map((c) => 0x1F1E6 + c - 65)),
        style: const TextStyle(fontSize: 24),
      );
    }
    return ClipRRect(borderRadius: BorderRadius.circular(4),
      child: SizedBox(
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
      ),
    );
  }
}
