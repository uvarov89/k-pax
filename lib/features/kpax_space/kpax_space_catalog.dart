import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pulse_vpn/features/kpax_space/kpax_space_html_data.dart';
import 'package:pulse_vpn/features/kpax_space/kpax_space_ui.dart';

/// All 19 screens from K-Pax-Full-Review.html (ids match the mock `screens` map).
enum KpaxSpacePageId {
  home,
  servers,
  account,
  login,
  settings,
  pro,
  dns,
  split,
  always,
  devices,
  paywall,
  invite,
  traffic,
  diagnostics,
  about,
  legal,
  onboarding,
  update,
  support,
}

extension KpaxSpacePageIdX on KpaxSpacePageId {
  String get htmlKey => name;

  bool get isTab =>
      this == KpaxSpacePageId.home ||
      this == KpaxSpacePageId.servers ||
      this == KpaxSpacePageId.account;

  String title(bool english) {
    final ru = (kKpaxHtmlScreensRu[htmlKey]![0] as String);
    if (!english) return ru;
    return switch (this) {
      KpaxSpacePageId.home => 'Home',
      KpaxSpacePageId.servers => 'Servers',
      KpaxSpacePageId.account => 'Account',
      KpaxSpacePageId.login => 'Sign-in',
      KpaxSpacePageId.settings => 'Settings',
      KpaxSpacePageId.pro => 'Connection settings',
      KpaxSpacePageId.dns => 'DNS Shield',
      KpaxSpacePageId.split => 'Split tunneling',
      KpaxSpacePageId.always => 'Always-on VPN',
      KpaxSpacePageId.devices => 'Devices',
      KpaxSpacePageId.paywall => 'Subscription',
      KpaxSpacePageId.invite => 'Invite a friend',
      KpaxSpacePageId.traffic => 'Statistics',
      KpaxSpacePageId.diagnostics => 'Diagnostics',
      KpaxSpacePageId.about => 'About',
      KpaxSpacePageId.legal => 'Documents',
      KpaxSpacePageId.onboarding => 'Welcome',
      KpaxSpacePageId.update => 'Update',
      KpaxSpacePageId.support => 'Support',
    };
  }

  String subtitle(bool english) {
    final ru = (kKpaxHtmlScreensRu[htmlKey]![1] as String);
    if (!english) return ru;
    return switch (this) {
      KpaxSpacePageId.home => 'Connection protected',
      KpaxSpacePageId.servers => 'Route selection',
      KpaxSpacePageId.account => 'Access and management',
      KpaxSpacePageId.login => 'Existing access methods',
      KpaxSpacePageId.settings => 'Every control stays in place',
      KpaxSpacePageId.pro => 'Network controls',
      KpaxSpacePageId.dns => 'Trusted networks and domain blocking',
      KpaxSpacePageId.split => 'App routing rules',
      KpaxSpacePageId.always => 'Android system protection',
      KpaxSpacePageId.devices => 'Connection control',
      KpaxSpacePageId.paywall => 'K-Pax access',
      KpaxSpacePageId.invite => 'Your referral link',
      KpaxSpacePageId.traffic => 'Current session',
      KpaxSpacePageId.diagnostics => 'Connection check',
      KpaxSpacePageId.about => 'K-Pax',
      KpaxSpacePageId.legal => 'Terms and privacy',
      KpaxSpacePageId.onboarding => 'Your connection space',
      KpaxSpacePageId.update => 'New K-Pax version',
      KpaxSpacePageId.support => 'We can help you connect',
    };
  }
}

@immutable
class KpaxSpaceCatalogBindings {
  const KpaxSpaceCatalogBindings({
    required this.data,
    required this.actions,
    required this.go,
    this.sessionLabel = '',
    this.trafficDown = '',
    this.trafficUp = '',
    this.versionLabel = '',
    this.referralLink = '',
    this.deviceRows = const [],
    this.dnsModeLabel = 'Выключен',
    this.protocolLabel = 'Автоматически',
    this.bypassLabel = 'Автоматически',
    this.ipv6Label = 'Вкл',
    this.reconnectLabel = 'Обычно',
    this.splitModeLabel = 'Все приложения',
    this.priceLabel = '110 ₽',
    this.periodLabel = '30 дней',
    this.onCopyReferral,
    this.onOpenSystemVpn,
    this.onCheckUpdate,
    this.onPay,
    this.onVerifyPayment,
    this.onProbeNodes,
    this.onRemoveDevice,
    this.onRefreshDevices,
    this.legalBody,
    this.liveBodyFor,
    this.loginEmailController,
    this.subscriptionLinkController,
    this.loginCodeController,
    this.onLoginEmail,
    this.onLoginTelegram,
    this.onAddSubscription,
    this.onConfirmLoginCode,
    this.onCancelLogin,
    this.loginExtra,
  });

  final KpaxSpaceData data;
  final KpaxSpaceActions actions;
  final ValueChanged<KpaxSpacePageId> go;
  final String sessionLabel;
  final String trafficDown;
  final String trafficUp;
  final String versionLabel;
  final String referralLink;
  final List<(String, String)> deviceRows;
  final String dnsModeLabel,
      protocolLabel,
      bypassLabel,
      ipv6Label,
      reconnectLabel,
      splitModeLabel,
      priceLabel,
      periodLabel;
  final VoidCallback? onCopyReferral;
  final VoidCallback? onOpenSystemVpn;
  final VoidCallback? onCheckUpdate;
  final VoidCallback? onPay;
  final VoidCallback? onVerifyPayment;
  final VoidCallback? onProbeNodes;
  final VoidCallback? onRemoveDevice;
  final VoidCallback? onRefreshDevices;
  /// Optional live LegalScreen content for the documents page only.
  final Widget? legalBody;
  /// Live production body for interactive pages (pro/paywall/dns/split).
  /// When non-null for [id], HTML mock blocks are not shown.
  /// Login stays on the HTML catalog (email / Telegram / import) — do not
  /// replace it with AccountScreen cards.
  final Widget? Function(KpaxSpacePageId id)? liveBodyFor;
  final TextEditingController? loginEmailController;
  final TextEditingController? subscriptionLinkController;
  final TextEditingController? loginCodeController;
  final VoidCallback? onLoginEmail;
  final VoidCallback? onLoginTelegram;
  final VoidCallback? onAddSubscription;
  final VoidCallback? onConfirmLoginCode;
  final VoidCallback? onCancelLogin;
  /// Waiting-state / saved-subscription chrome under the HTML login blocks.
  final Widget? loginExtra;
}

/// Renders one HTML screen by id — same blocks as Full-Review `render()`.
class KpaxSpaceCatalogPage extends StatelessWidget {
  const KpaxSpaceCatalogPage({
    super.key,
    required this.id,
    required this.bindings,
    this.leading,
  });

  final KpaxSpacePageId id;
  final KpaxSpaceCatalogBindings bindings;

  /// Optional chrome above HTML blocks (home power control).
  final Widget? leading;

  bool get english => bindings.data.english;
  String tr(String ru, String en) => english ? en : ru;

  @override
  Widget build(BuildContext context) {
    final live = bindings.liveBodyFor?.call(id);
    if (live != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  id.title(english),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -.8,
                    height: 1.3,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    id.subtitle(english),
                    style: const TextStyle(
                      color: KpaxSpaceTokens.secondary,
                      fontSize: 13,
                      height: 1.7,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: live),
        ],
      );
    }

    final entry = kKpaxHtmlScreensRu[id.htmlKey]!;
    final blocks = (entry[2] as List).cast<List<Object?>>();
    final platform = bindings.data.isWindows
        ? 'windows'
        : bindings.data.isAndroid
            ? 'android'
            : 'ios';

    // Home: HTML keeps h2/sub, but live status lives in the power chrome (`leading`).
    // Avoid a second static "Соединение защищено" while disconnected/error.
    final showHeading = id != KpaxSpacePageId.home || leading == null;
    final children = <Widget>[
      if (showHeading) ...[
        Text(
          id.title(english),
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w500,
            letterSpacing: -.8,
            height: 1.3,
          ),
        ),
        // HTML: p.sub{font-size:13px;line-height:1.7;margin:0 0 24px}
        Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Text(
            id.subtitle(english),
            style: const TextStyle(
              color: KpaxSpaceTokens.secondary,
              fontSize: 13,
              height: 1.7,
            ),
          ),
        ),
      ],
      if (leading != null) leading!,
    ];

    var injectedDevices = false;
    for (final raw in blocks) {
      if (!_platformAllows(raw, platform)) continue;
      if (id == KpaxSpacePageId.devices &&
          !injectedDevices &&
          bindings.deviceRows.isNotEmpty &&
          raw.isNotEmpty &&
          raw[0] == 'row') {
        children.add(KpaxSpaceDevicesBlock(bindings: bindings));
        injectedDevices = true;
      }
      final built = _block(context, raw);
      if (built != null) children.add(built);
    }

    if (id == KpaxSpacePageId.legal && bindings.legalBody != null) {
      children.add(const SizedBox(height: 12));
      children.add(bindings.legalBody!);
    }
    if (id == KpaxSpacePageId.login && bindings.loginExtra != null) {
      children.add(const SizedBox(height: 12));
      children.add(bindings.loginExtra!);
    }

    // HTML: article{padding:12px 24px 24px}
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  /// Same filter as HTML `go()` platform gate.
  bool _platformAllows(List<Object?> r, String platform) {
    final type = r[0] as String;
    String? tag;
    if (type == 'route' && r.length > 4) tag = r[4] as String?;
    if (type == 'switch' && r.length > 3) tag = r[3] as String?;
    if (type == 'button' && r.length > 2) tag = r[2] as String?;
    if (tag == null || tag.isEmpty) return true;
    if (tag == 'mobile') return platform != 'windows';
    if (tag == 'split') return platform != 'ios';
    return tag == platform;
  }

  Widget? _block(BuildContext context, List<Object?> r) {
    final type = r[0] as String;
    final a = r.length > 1 ? r[1] : null;
    final b = r.length > 2 ? r[2] : null;
    final c = r.length > 3 ? r[3] : null;
    switch (type) {
      case 'group':
        // HTML: .group{font-size:10px;letter-spacing:1.8px;margin:28px 0 13px}
        return Padding(
          padding: const EdgeInsets.only(top: 28, bottom: 13),
          child: Text(
            '$a',
            style: const TextStyle(
              color: KpaxSpaceTokens.secondary,
              fontSize: 10,
              letterSpacing: 1.8,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
        );
      case 'hint':
        // HTML: .hint{font-size:12px;line-height:1.85;margin:15px 0}
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 15),
          child: Text(
            '$a',
            style: const TextStyle(
              color: KpaxSpaceTokens.secondary,
              fontSize: 12,
              height: 1.85,
            ),
          ),
        );
      case 'hero':
        // HTML: .hero strong{font-size:40px;letter-spacing:-1px;font-weight:500}
        return Padding(
          padding: const EdgeInsets.fromLTRB(0, 20, 0, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                id == KpaxSpacePageId.paywall
                    ? (bindings.priceLabel.isEmpty ? '$a' : bindings.priceLabel)
                    : id == KpaxSpacePageId.traffic
                        ? (bindings.sessionLabel.isEmpty
                            ? '$a'
                            : bindings.sessionLabel)
                        : '$a',
                style: const TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -1,
                  height: 1.15,
                  color: KpaxSpaceTokens.foreground,
                ),
              ),
              Text(
                id == KpaxSpacePageId.paywall
                    ? (bindings.periodLabel.isEmpty ? '$b' : bindings.periodLabel)
                    : '$b',
                style: const TextStyle(
                  color: KpaxSpaceTokens.secondary,
                  fontSize: 14,
                  height: 2.5,
                ),
              ),
            ],
          ),
        );
      case 'session':
        // HTML: .session{font-size:12px;line-height:1.8;padding:4px 0 25px}
        final live = bindings.sessionLabel.isEmpty
            ? '$a'
            : (bindings.trafficDown.isEmpty && bindings.trafficUp.isEmpty
                ? bindings.sessionLabel
                : '${bindings.sessionLabel} · ↓ ${bindings.trafficDown} · ↑ ${bindings.trafficUp}');
        return Padding(
          padding: const EdgeInsets.fromLTRB(0, 4, 0, 25),
          child: Text(
            live,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: KpaxSpaceTokens.secondary,
              fontSize: 12,
              height: 1.8,
            ),
          ),
        );
      case 'input':
        final isReferral = id == KpaxSpacePageId.invite;
        final hint = '$a';
        final TextEditingController? liveController = isReferral
            ? null
            : (hint == 'Электронная почта'
                  ? bindings.loginEmailController
                  : hint == 'Ссылка подписки'
                  ? bindings.subscriptionLinkController
                  : null);
        return Padding(
          // HTML: .input{margin:8px 0 14px; padding:14px; radius:12; border:#29343f}
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 14),
          child: TextField(
            readOnly: isReferral,
            controller: isReferral
                ? TextEditingController(text: bindings.referralLink)
                : liveController,
            keyboardType: hint == 'Электронная почта'
                ? TextInputType.emailAddress
                : TextInputType.url,
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(
              color: KpaxSpaceTokens.foreground,
              fontSize: 14,
            ),
            decoration: InputDecoration(
              hintText: hint,
              filled: true,
              fillColor: KpaxSpaceTokens.panel,
              contentPadding: const EdgeInsets.all(14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: KpaxSpaceTokens.hairline),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: KpaxSpaceTokens.hairline),
              ),
            ),
          ),
        );
      case 'select':
        final options = '$b'.split('|');
        var value = options.first;
        if (id == KpaxSpacePageId.pro) {
          if (a == 'Протокол') value = bindings.protocolLabel;
          if (a == 'Обход ограничений') value = bindings.bypassLabel;
          if (a == 'IPv6') value = bindings.ipv6Label;
          if (a == 'Переподключение') value = bindings.reconnectLabel;
        }
        if (id == KpaxSpacePageId.split && a == 'Режим') {
          value = bindings.splitModeLabel;
        }
        if (id == KpaxSpacePageId.settings && a == 'Язык') {
          value = bindings.data.language;
        }
        if (!options.contains(value)) value = options.first;
        return DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: KpaxSpaceTokens.hairline)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '$a',
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: KpaxSpaceTokens.foreground,
                    ),
                  ),
                ),
                DropdownButton<String>(
                  value: value,
                  underline: const SizedBox.shrink(),
                  style: const TextStyle(
                    fontSize: 11,
                    color: KpaxSpaceTokens.foreground,
                    fontFamily: KpaxSpaceTokens.font,
                  ),
                  dropdownColor: KpaxSpaceTokens.panel,
                  items: [
                    for (final o in options)
                      DropdownMenuItem(value: o, child: Text(o)),
                  ],
                  onChanged: (a == 'Язык')
                      ? (_) => bindings.actions.onLanguage?.call()
                      : (id == KpaxSpacePageId.pro ||
                              id == KpaxSpacePageId.split)
                          ? (_) => bindings.actions.onNetwork?.call()
                          : null,
                ),
              ],
            ),
          ),
        );
      case 'route':
        final target = KpaxSpacePageId.values.byName('$b');
        return KpaxSpaceRow(
          title: '$a',
          subtitle: c == null ? '' : '$c',
          tinted: id == KpaxSpacePageId.home,
          onTap: () => bindings.go(target),
        );
      case 'switch':
        final label = '$a';
        var on = b == true;
        VoidCallback? toggle;
        final actions = bindings.actions;
        if (label == 'Автоподключение при запуске') {
          on = bindings.data.autoConnect;
          toggle = () => actions.onAutoConnect?.call(!on);
        } else if (label == 'Автоподключение по Wi-Fi') {
          on = bindings.data.autoConnectWifi;
          toggle = () => actions.onAutoConnectWifi?.call(!on);
        } else if (label == 'Автоподключение по мобильной сети') {
          on = bindings.data.autoConnectMobile;
          toggle = () => actions.onAutoConnectMobile?.call(!on);
        } else if (label == 'Запускать с Windows') {
          on = bindings.data.launchAtLogin;
          toggle = () => actions.onLaunchAtLogin?.call(!on);
        } else if (label == 'Запоминать последнюю страну') {
          on = bindings.data.rememberLastCountry;
          toggle = () => actions.onRememberLastCountry?.call(!on);
        } else if (label == 'Диагностика соединения') {
          on = bindings.data.diagnosticsEnabled;
          toggle = () => actions.onDiagnosticsEnabled?.call(!on);
        } else if (label == 'Подсказки в приложении') {
          on = bindings.data.notifications;
          toggle = () => actions.onNotifications?.call(!on);
        }
        return _HtmlToggleRow(label: label, value: on, onChanged: toggle);
      case 'button':
        // HTML: first `.btn` on a page is filled; following are outline.
        final filled = _isPrimaryButton('$a');
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: SizedBox(
            width: double.infinity,
            child: filled
                ? FilledButton(
                    onPressed: _buttonAction('$a'),
                    child: Text('$a'),
                  )
                : OutlinedButton(
                    onPressed: _buttonAction('$a'),
                    child: Text('$a'),
                  ),
          ),
        );
      case 'row':
        var left = '$a';
        var right = '$b';
        if (id == KpaxSpacePageId.about && left == 'Версия') {
          right = bindings.versionLabel.isEmpty ? right : bindings.versionLabel;
        }
        if (id == KpaxSpacePageId.traffic) {
          if (left == 'Получено' && bindings.trafficDown.isNotEmpty) {
            right = bindings.trafficDown;
          }
          if (left == 'Отправлено' && bindings.trafficUp.isNotEmpty) {
            right = bindings.trafficUp;
          }
        }
        if (id == KpaxSpacePageId.devices && bindings.deviceRows.isNotEmpty) {
          return null;
        }
        return KpaxSpaceRow(
          title: left,
          trailing: Text(
            right,
            style: const TextStyle(
              color: KpaxSpaceTokens.secondary,
              fontSize: 14,
            ),
          ),
          showChevron: false,
        );
      case 'chips':
        final parts = '$a'.split('|');
        final active = bindings.dnsModeLabel;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in parts)
                _HtmlChip(
                  label: p,
                  active: p == active || (active.isEmpty && p == parts.first),
                  onTap: () => bindings.actions.onNetwork?.call(),
                ),
            ],
          ),
        );
      case 'radio':
        final locs = bindings.data.locations;
        if (locs.isNotEmpty) {
          final selected = bindings.data.selectedLocationId;
          return Column(
            children: [
              for (final loc in locs)
                KpaxSpaceRow(
                  leading: loc.isAuto
                      ? const Text(
                          '◎',
                          style: TextStyle(
                            fontSize: 22,
                            color: KpaxSpaceTokens.accent,
                            height: 1,
                          ),
                        )
                      : KpaxSpaceFlag(code: loc.countryCode),
                  title: loc.name,
                  subtitle: loc.subtitle,
                  trailing: _HtmlRadio(selected: loc.id == selected),
                  showChevron: false,
                  onTap: () => bindings.actions.onSelectLocation(loc.id),
                ),
            ],
          );
        }
        final sample = '$a'.split('|');
        return Column(
          children: [
            for (var i = 0; i < sample.length; i++)
              KpaxSpaceRow(
                leading: i == 0
                    ? const Text(
                        '◎',
                        style: TextStyle(
                          fontSize: 22,
                          color: KpaxSpaceTokens.accent,
                          height: 1,
                        ),
                      )
                    : KpaxSpaceFlag(
                        code: const ['', 'DE', 'FI', 'PL'][i.clamp(0, 3)],
                      ),
                title: sample[i],
                trailing: _HtmlRadio(selected: i == 0),
                showChevron: false,
              ),
          ],
        );
      default:
        return null;
    }
  }

  /// HTML `.btn:first-of-type` — first button on the current page is filled.
  bool _isPrimaryButton(String label) {
    final entry = kKpaxHtmlScreensRu[id.htmlKey]!;
    final blocks = (entry[2] as List).cast<List<Object?>>();
    for (final block in blocks) {
      if (block.isEmpty || block[0] != 'button') continue;
      return block.length > 1 && block[1] == label;
    }
    return false;
  }

  VoidCallback? _buttonAction(String label) {
    final a = bindings.actions;
    switch (label) {
      case 'Обновить список':
        if (id == KpaxSpacePageId.devices) return bindings.onRefreshDevices;
        return a.onRefreshLocations;
      case 'Выйти из аккаунта':
        return a.onLogout;
      case 'Получить ссылку для входа':
        return bindings.onLoginEmail ?? a.onProfile;
      case 'Войти через Telegram':
        return bindings.onLoginTelegram ?? a.onProfile;
      case 'Добавить подписку':
        return bindings.onAddSubscription ?? a.onProfile;
      case 'Завершить работу':
        return a.onQuit;
      case 'Проверить узлы':
        return bindings.onProbeNodes ?? a.onNetwork;
      case 'Сохранить':
        return a.onNetwork;
      case 'Обновить приложения':
        return a.onSplitTunnel;
      case 'Открыть системные настройки VPN':
        return bindings.onOpenSystemVpn ?? a.onAlwaysOn;
      case 'Отключить выбранное устройство':
        return bindings.onRemoveDevice;
      case 'Продолжить оплату':
        return bindings.onPay ?? a.onRenew;
      case 'Проверить статус оплаты':
        return bindings.onVerifyPayment ?? a.onRenew;
      case 'Скопировать ссылку':
        return bindings.onCopyReferral ??
            () {
              if (bindings.referralLink.isEmpty) return;
              Clipboard.setData(ClipboardData(text: bindings.referralLink));
            };
      case 'Проверить обновления':
      case 'Обновить приложение':
        return bindings.onCheckUpdate;
      case 'Позже':
        return () => bindings.go(KpaxSpacePageId.home);
      default:
        return null;
    }
  }
}

/// Devices page prefers live rows from the controller when available.
class KpaxSpaceDevicesBlock extends StatelessWidget {
  const KpaxSpaceDevicesBlock({super.key, required this.bindings});
  final KpaxSpaceCatalogBindings bindings;

  @override
  Widget build(BuildContext context) {
    if (bindings.deviceRows.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        for (final row in bindings.deviceRows)
          KpaxSpaceRow(
            title: row.$1,
            trailing: Text(
              row.$2,
              style: const TextStyle(
                color: KpaxSpaceTokens.secondary,
                fontSize: 14,
              ),
            ),
            showChevron: false,
          ),
      ],
    );
  }
}

/// HTML `.toggle` / `.toggle.on` (37×22).
class _HtmlToggleRow extends StatelessWidget {
  const _HtmlToggleRow({
    required this.label,
    required this.value,
    this.onChanged,
  });
  final String label;
  final bool value;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: KpaxSpaceTokens.hairline)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 62),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: KpaxSpaceTokens.foreground,
                  ),
                ),
              ),
              GestureDetector(
                onTap: onChanged,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 37,
                  height: 22,
                  decoration: BoxDecoration(
                    color: value
                        ? KpaxSpaceTokens.toggleOn
                        : KpaxSpaceTokens.toggleOff,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Align(
                    alignment: value
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: value
                            ? KpaxSpaceTokens.foreground
                            : KpaxSpaceTokens.toggleKnobOff,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// HTML `.chips button` / `.active`.
class _HtmlChip extends StatelessWidget {
  const _HtmlChip({
    required this.label,
    required this.active,
    this.onTap,
  });
  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: KpaxSpaceTokens.panel,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active
                ? KpaxSpaceTokens.chipActiveBorder
                : KpaxSpaceTokens.hairline,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: active
                ? KpaxSpaceTokens.accent
                : KpaxSpaceTokens.secondary,
          ),
        ),
      ),
    );
  }
}

/// HTML radio accent for server list.
class _HtmlRadio extends StatelessWidget {
  const _HtmlRadio({required this.selected});
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? KpaxSpaceTokens.accent : KpaxSpaceTokens.hairline,
          width: 2,
        ),
      ),
      child: selected
          ? Center(
              child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: KpaxSpaceTokens.accent,
                  shape: BoxShape.circle,
                ),
              ),
            )
          : null,
    );
  }
}
