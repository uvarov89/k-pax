import 'package:flutter/material.dart';
import 'package:pulse_vpn/features/kpax_space/kpax_space_ui.dart';

/// All 19 screens from K-Pax-Full-Review.html.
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
  bool get isTab =>
      this == KpaxSpacePageId.home ||
      this == KpaxSpacePageId.servers ||
      this == KpaxSpacePageId.account;

  String title(bool english) => switch (this) {
    KpaxSpacePageId.home => english ? 'Home' : 'Главная',
    KpaxSpacePageId.servers => english ? 'Servers' : 'Серверы',
    KpaxSpacePageId.account => english ? 'Account' : 'Аккаунт',
    KpaxSpacePageId.login => english ? 'Sign-in' : 'Вход и подписки',
    KpaxSpacePageId.settings => english ? 'Settings' : 'Настройки',
    KpaxSpacePageId.pro =>
      english ? 'Connection settings' : 'Параметры соединения',
    KpaxSpacePageId.dns => 'DNS Shield',
    KpaxSpacePageId.split =>
      english ? 'Split tunneling' : 'Раздельный туннель',
    KpaxSpacePageId.always => 'Always-on VPN',
    KpaxSpacePageId.devices => english ? 'Devices' : 'Устройства',
    KpaxSpacePageId.paywall => english ? 'Subscription' : 'Подписка',
    KpaxSpacePageId.invite => english ? 'Invite a friend' : 'Пригласить друга',
    KpaxSpacePageId.traffic => english ? 'Statistics' : 'Статистика',
    KpaxSpacePageId.diagnostics => english ? 'Diagnostics' : 'Диагностика',
    KpaxSpacePageId.about => english ? 'About' : 'О приложении',
    KpaxSpacePageId.legal => english ? 'Documents' : 'Документы',
    KpaxSpacePageId.onboarding =>
      english ? 'Welcome' : 'Добро пожаловать',
    KpaxSpacePageId.update => english ? 'Update' : 'Обновление',
    KpaxSpacePageId.support => english ? 'Support' : 'Поддержка',
  };

  String subtitle(bool english) => switch (this) {
    KpaxSpacePageId.home =>
      english ? 'Connection protected' : 'Соединение защищено',
    KpaxSpacePageId.servers =>
      english ? 'Route selection' : 'Выбор маршрута',
    KpaxSpacePageId.account =>
      english ? 'Access and management' : 'Доступ и управление',
    KpaxSpacePageId.login =>
      english ? 'Existing access methods' : 'Существующие способы доступа',
    KpaxSpacePageId.settings => english
        ? 'Every control stays in place'
        : 'Все параметры на своих местах',
    KpaxSpacePageId.pro => english ? 'Network controls' : 'Управление сетью',
    KpaxSpacePageId.dns => english
        ? 'Trusted networks and domain blocking'
        : 'Доверенные сети и блокировка доменов',
    KpaxSpacePageId.split =>
      english ? 'App routing rules' : 'Правила для приложений',
    KpaxSpacePageId.always =>
      english ? 'Android system protection' : 'Системная защита Android',
    KpaxSpacePageId.devices =>
      english ? 'Connection control' : 'Контроль подключений',
    KpaxSpacePageId.paywall => english ? 'K-Pax access' : 'Доступ K-Pax',
    KpaxSpacePageId.invite =>
      english ? 'Your referral link' : 'Ваша реферальная ссылка',
    KpaxSpacePageId.traffic =>
      english ? 'Current session' : 'Текущее соединение',
    KpaxSpacePageId.diagnostics =>
      english ? 'Connection check' : 'Проверка соединения',
    KpaxSpacePageId.about => 'K-Pax',
    KpaxSpacePageId.legal =>
      english ? 'Terms and privacy' : 'Условия и конфиденциальность',
    KpaxSpacePageId.onboarding =>
      english ? 'Your connection space' : 'Ваше пространство связи',
    KpaxSpacePageId.update =>
      english ? 'New K-Pax version' : 'Новая версия K-Pax',
    KpaxSpacePageId.support =>
      english ? 'We can help you connect' : 'Поможем с подключением',
  };
}

@immutable
class KpaxSpaceCatalogBindings {
  const KpaxSpaceCatalogBindings({
    required this.data,
    required this.actions,
    required this.go,
    this.sessionLabel = '',
    this.trafficLabel = '',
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
    this.body,
  });

  final KpaxSpaceData data;
  final KpaxSpaceActions actions;
  final ValueChanged<KpaxSpacePageId> go;
  final String sessionLabel, trafficLabel, versionLabel, referralLink;
  final List<(String, String)> deviceRows;
  final String dnsModeLabel,
      protocolLabel,
      bypassLabel,
      ipv6Label,
      reconnectLabel,
      splitModeLabel,
      priceLabel,
      periodLabel;
  /// Optional live body for pages that host full production forms.
  final Widget? body;
}

/// Renders one of the 19 HTML screens with the shared space chrome.
class KpaxSpaceCatalogPage extends StatelessWidget {
  const KpaxSpaceCatalogPage({
    super.key,
    required this.id,
    required this.bindings,
  });

  final KpaxSpacePageId id;
  final KpaxSpaceCatalogBindings bindings;

  bool get english => bindings.data.english;
  String tr(String ru, String en) => english ? en : ru;

  @override
  Widget build(BuildContext context) {
    if (bindings.body != null &&
        (id == KpaxSpacePageId.login ||
            id == KpaxSpacePageId.dns ||
            id == KpaxSpacePageId.split ||
            id == KpaxSpacePageId.pro ||
            id == KpaxSpacePageId.paywall ||
            id == KpaxSpacePageId.legal)) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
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
          Text(
            id.subtitle(english),
            style: const TextStyle(
              color: KpaxSpaceTokens.secondary,
              fontSize: 15,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          bindings.body!,
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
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
        Text(
          id.subtitle(english),
          style: const TextStyle(
            color: KpaxSpaceTokens.secondary,
            fontSize: 15,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 8),
        ..._rows(),
      ],
    );
  }

  List<Widget> _rows() {
    final a = bindings.actions;
    final d = bindings.data;
    final go = bindings.go;
    switch (id) {
      case KpaxSpacePageId.home:
      case KpaxSpacePageId.servers:
      case KpaxSpacePageId.account:
      case KpaxSpacePageId.settings:
        return const [];
      case KpaxSpacePageId.login:
        return [
          _group(tr('ВОЙТИ', 'SIGN IN')),
          _input(tr('Электронная почта', 'Email')),
          _btn(tr('Получить ссылку для входа', 'Get sign-in link'), a.onProfile),
          _outline(tr('Войти через Telegram', 'Sign in with Telegram'), a.onProfile),
          _group(tr('ИМПОРТ ПОДПИСКИ', 'IMPORT SUBSCRIPTION')),
          _input(tr('Ссылка подписки', 'Subscription link')),
          _btn(tr('Добавить подписку', 'Add subscription'), a.onProfile),
          _group(tr('СОХРАНЁННЫЕ ПОДПИСКИ', 'SAVED SUBSCRIPTIONS')),
          _hint(
            tr(
              'Список сохранённых подписок, переключение и удаление остаются в полном экране входа. Предпросмотр не отправляет запросы авторизации.',
              'Saved subscriptions stay in the full sign-in screen. This preview does not send auth requests.',
            ),
          ),
          _outline(tr('Открыть полный вход', 'Open full sign-in'), a.onProfile),
        ];
      case KpaxSpacePageId.pro:
        return [
          _group(tr('ПРОТОКОЛ', 'PROTOCOL')),
          _select(tr('Протокол', 'Protocol'), bindings.protocolLabel, a.onNetwork),
          _select(
            tr('Обход ограничений', 'Bypass'),
            bindings.bypassLabel,
            a.onNetwork,
          ),
          _switch(tr('DNS через туннель', 'DNS through tunnel'), true, null),
          _switch('Kill Switch', false, null),
          _hint(
            tr(
              'Доступность Kill Switch и ограничения Windows определяет существующая проверка возможностей платформы.',
              'Kill Switch availability follows the existing platform capability check.',
            ),
          ),
          _switch(tr('Резервный протокол', 'Fallback protocol'), true, null),
          const Divider(height: 1),
          KpaxSpaceRow(
            title: 'DNS Shield',
            subtitle: tr(
              'Блокировка доменов и доверенные сети',
              'Domain blocking and trusted networks',
            ),
            onTap: () => go(KpaxSpacePageId.dns),
          ),
          _select('IPv6', bindings.ipv6Label, a.onNetwork),
          _select(
            tr('Переподключение', 'Reconnect'),
            bindings.reconnectLabel,
            a.onNetwork,
          ),
          _btn(tr('Проверить узлы', 'Probe nodes'), a.onNetwork),
          _hint(
            tr(
              'Результаты проверки и ограничения доступа сохраняются в действующих параметрах соединения.',
              'Probe results stay in the live connection settings sheet.',
            ),
          ),
          _outline(
            tr('Открыть полные параметры', 'Open full settings'),
            a.onNetwork,
          ),
        ];
      case KpaxSpacePageId.dns:
        return [
          _chips(bindings.dnsModeLabel),
          _switch(
            tr(
              'Приостанавливать VPN в доверенных сетях',
              'Pause VPN on trusted networks',
            ),
            false,
            null,
          ),
          _group(tr('ДОВЕРЕННЫЕ СЕТИ', 'TRUSTED NETWORKS')),
          _input(
            tr(
              'Идентификаторы сетей через запятую',
              'Network ids, comma-separated',
            ),
          ),
          _btn(tr('Сохранить', 'Save'), () => go(KpaxSpacePageId.dns)),
          _hint(
            tr(
              'В приложении используются существующие режимы и политика DNS Shield.',
              'The app keeps the existing DNS Shield modes and policy.',
            ),
          ),
          _outline(
            tr('Открыть DNS Shield', 'Open DNS Shield'),
            a.onNetwork,
          ),
        ];
      case KpaxSpacePageId.split:
        return [
          _select(tr('Режим', 'Mode'), bindings.splitModeLabel, a.onSplitTunnel),
          _input(tr('Поиск приложения', 'Search apps')),
          _switch(tr('Браузер', 'Browser'), true, null),
          _switch(tr('Мессенджер', 'Messenger'), false, null),
          _switch(tr('Рабочее приложение', 'Work app'), false, null),
          _btn(tr('Обновить приложения', 'Refresh apps'), a.onSplitTunnel),
          _hint(
            tr(
              'Android: пакетные идентификаторы. Windows: существующий список приложений и правила.',
              'Android: package ids. Windows: the existing app list and rules.',
            ),
          ),
          _outline(
            tr('Открыть полный список', 'Open full list'),
            a.onSplitTunnel,
          ),
        ];
      case KpaxSpacePageId.always:
        return [
          _hint(
            tr(
              'Переход в настройки VPN устройства и существующая инструкция Always-on. Поддержка определяется платформой.',
              'Opens device VPN settings and the existing Always-on guidance. Support is platform-defined.',
            ),
          ),
          _btn(
            tr(
              'Открыть системные настройки VPN',
              'Open system VPN settings',
            ),
            a.onAlwaysOn,
          ),
        ];
      case KpaxSpacePageId.devices:
        final rows = bindings.deviceRows.isEmpty
            ? [
                (
                  tr('Это устройство', 'This device'),
                  tr('Активно', 'Active'),
                ),
              ]
            : bindings.deviceRows;
        return [
          for (final row in rows) ...[
            const Divider(height: 1),
            KpaxSpaceRow(
              title: row.$1,
              subtitle: row.$2,
              trailing: const SizedBox.shrink(),
            ),
          ],
          const Divider(height: 1),
          const SizedBox(height: 10),
          _btn(
            tr('Отключить выбранное устройство', 'Remove selected device'),
            a.onDevices,
          ),
          _outline(tr('Обновить список', 'Refresh list'), a.onDevices),
          _hint(
            tr(
              'Удаление устройства требует существующего подтверждения.',
              'Removing a device still uses the existing confirmation flow.',
            ),
          ),
        ];
      case KpaxSpacePageId.paywall:
        return [
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bindings.priceLabel,
                  style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -1,
                  ),
                ),
                Text(
                  bindings.periodLabel,
                  style: const TextStyle(
                    color: KpaxSpaceTokens.secondary,
                    height: 2.5,
                  ),
                ),
              ],
            ),
          ),
          _select(tr('Период', 'Period'), bindings.periodLabel, a.onRenew),
          _btn(tr('Продолжить оплату', 'Continue to payment'), a.onRenew),
          _outline(
            tr('Проверить статус оплаты', 'Check payment status'),
            a.onRenew,
          ),
          _hint(
            tr(
              'Цена, периоды и статусы берутся из существующего сценария K-Pax.',
              'Price, periods and statuses come from the existing K-Pax flow.',
            ),
          ),
        ];
      case KpaxSpacePageId.invite:
        return [
          _hint(
            tr(
              'Условия и ссылка берутся из существующего аккаунта.',
              'Terms and the link come from the existing account.',
            ),
          ),
          _input(
            bindings.referralLink.isEmpty
                ? tr('Реферальная ссылка аккаунта', 'Account referral link')
                : bindings.referralLink,
          ),
          _btn(tr('Скопировать ссылку', 'Copy link'), a.onInvite),
        ];
      case KpaxSpacePageId.traffic:
        return [
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bindings.sessionLabel.isEmpty
                      ? '00:00:00'
                      : bindings.sessionLabel,
                  style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -1,
                  ),
                ),
                Text(
                  tr('Длительность сессии', 'Session duration'),
                  style: const TextStyle(
                    color: KpaxSpaceTokens.secondary,
                    height: 2.5,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          KpaxSpaceRow(
            title: tr('Получено / отправлено', 'Down / up'),
            subtitle: bindings.trafficLabel.isEmpty
                ? '—'
                : bindings.trafficLabel,
            trailing: const SizedBox.shrink(),
          ),
          const Divider(height: 1),
          _hint(
            tr(
              'В приложении отображается статистика существующего контроллера.',
              'The app shows live controller traffic stats.',
            ),
          ),
        ];
      case KpaxSpacePageId.diagnostics:
        return [
          _switch(
            tr('Диагностика соединения', 'Connection diagnostics'),
            d.diagnosticsEnabled,
            a.onDiagnosticsEnabled,
          ),
          _hint(
            tr(
              'Используются текущие правила диагностики и обработки данных.',
              'Current diagnostics rules and data handling stay in place.',
            ),
          ),
          const Divider(height: 1),
          KpaxSpaceRow(
            title: tr('Проверка узлов', 'Node probe'),
            subtitle: tr('Результаты и время отклика', 'Results and latency'),
            onTap: () => go(KpaxSpacePageId.pro),
          ),
          const Divider(height: 1),
          KpaxSpaceRow(
            title: tr('Поддержка', 'Support'),
            onTap: () => go(KpaxSpacePageId.support),
          ),
        ];
      case KpaxSpacePageId.about:
        return [
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'K-Pax',
                  style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -1,
                  ),
                ),
                Text(
                  tr('Защищённое соединение', 'Private connection'),
                  style: const TextStyle(
                    color: KpaxSpaceTokens.secondary,
                    height: 2.5,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          KpaxSpaceRow(
            title: tr('Версия', 'Version'),
            subtitle: bindings.versionLabel.isEmpty
                ? tr(
                    'Из установленного приложения',
                    'From the installed app',
                  )
                : bindings.versionLabel,
            trailing: const SizedBox.shrink(),
          ),
          const Divider(height: 1),
          KpaxSpaceRow(
            title: tr('Проверить обновления', 'Check for updates'),
            onTap: () => go(KpaxSpacePageId.update),
          ),
          const Divider(height: 1),
          KpaxSpaceRow(
            title: tr('Условия использования', 'Terms of use'),
            onTap: () => go(KpaxSpacePageId.legal),
          ),
          const Divider(height: 1),
          KpaxSpaceRow(
            title: tr('Конфиденциальность', 'Privacy'),
            onTap: () => go(KpaxSpacePageId.legal),
          ),
          const Divider(height: 1),
          KpaxSpaceRow(
            title: tr('Поддержка', 'Support'),
            onTap: () => go(KpaxSpacePageId.support),
          ),
          const Divider(height: 1),
          KpaxSpaceRow(
            title: tr('Обновление', 'Update'),
            subtitle: tr(
              'Состояния загрузки и ошибки',
              'Download states and errors',
            ),
            onTap: () => go(KpaxSpacePageId.update),
          ),
          if (a.onAbout != null) ...[
            const SizedBox(height: 10),
            _outline(tr('Полный экран «О приложении»', 'Full About screen'), a.onAbout),
          ],
        ];
      case KpaxSpacePageId.legal:
        return [
          _hint(
            tr(
              'Оригинальный текст и ссылки LegalScreen сохраняются полностью.',
              'The original LegalScreen text and links stay intact.',
            ),
          ),
          _group(tr('ЧИТАЕМОСТЬ', 'READABILITY')),
          _hint(
            tr(
              'Длинный текст прокручивается, ссылки остаются доступными.',
              'Long text scrolls and links stay available.',
            ),
          ),
          _outline(tr('Открыть документы', 'Open documents'), a.onAbout),
        ];
      case KpaxSpacePageId.onboarding:
        return [
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'K-Pax',
                  style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -1,
                  ),
                ),
                Text(
                  tr(
                    'Подключение для ваших устройств',
                    'Connection for your devices',
                  ),
                  style: const TextStyle(
                    color: KpaxSpaceTokens.secondary,
                    height: 2.5,
                  ),
                ),
              ],
            ),
          ),
          _hint(
            tr(
              'Существующие шаги знакомства, вход и разрешения сохраняются.',
              'Existing onboarding steps, sign-in and permissions stay intact.',
            ),
          ),
          const Divider(height: 1),
          KpaxSpaceRow(
            title: tr('Продолжить', 'Continue'),
            onTap: () => go(KpaxSpacePageId.login),
          ),
        ];
      case KpaxSpacePageId.update:
        return [
          _hint(
            tr(
              'Используется существующая проверка обновлений для текущей платформы.',
              'Uses the existing update check for the current platform.',
            ),
          ),
          _btn(
            tr('Обновить приложение', 'Update the app'),
            a.onAbout,
          ),
          _outline(tr('Позже', 'Later'), null),
          _hint(
            tr(
              'Загрузка, проверка, установка, ошибки и повтор остаются частью действующего механизма обновлений.',
              'Download, verify, install, errors and retry stay in the live updater.',
            ),
          ),
        ];
      case KpaxSpacePageId.support:
        return [
          _hint(
            tr(
              'В приложении открывается действующий контакт поддержки K-Pax.',
              'The app opens the live K-Pax support contact.',
            ),
          ),
          const Divider(height: 1),
          KpaxSpaceRow(
            title: tr('Диагностика', 'Diagnostics'),
            onTap: () => go(KpaxSpacePageId.diagnostics),
          ),
          const SizedBox(height: 10),
          _btn(tr('Написать в поддержку', 'Contact support'), a.onSupport),
        ];
    }
  }

  Widget _group(String text) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 13),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 10,
        color: KpaxSpaceTokens.secondary,
        fontWeight: FontWeight.w500,
        letterSpacing: 1.8,
      ),
    ),
  );

  Widget _hint(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 15),
    child: Text(
      text,
      style: const TextStyle(
        color: KpaxSpaceTokens.secondary,
        fontSize: 12,
        height: 1.85,
      ),
    ),
  );

  Widget _btn(String label, VoidCallback? onPressed) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: KpaxSpaceButton(label: label, onPressed: onPressed),
  );

  Widget _outline(String label, VoidCallback? onPressed) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: KpaxSpaceOutlineButton(label: label, onPressed: onPressed),
  );

  Widget _input(String hint) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: TextField(
      enabled: false,
      decoration: InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: const Color(0xFF0B1119),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF29343F)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF29343F)),
        ),
      ),
    ),
  );

  Widget _select(String title, String value, VoidCallback? onTap) => Column(
    children: [
      const Divider(height: 1),
      KpaxSpaceRow(title: title, subtitle: value, onTap: onTap),
    ],
  );

  Widget _switch(String title, bool value, ValueChanged<bool>? onChanged) =>
      Column(
        children: [
          const Divider(height: 1),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 62),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(fontSize: 14, height: 1.5),
                    ),
                  ),
                  Switch(
                    value: value,
                    onChanged: onChanged,
                    activeThumbColor: KpaxSpaceTokens.foreground,
                    activeTrackColor: const Color(0xFF51747A),
                    inactiveTrackColor: const Color(0xFF30373D),
                  ),
                ],
              ),
            ),
          ),
        ],
      );

  Widget _chips(String active) {
    const modes = ['Выключен', 'Стандартный', 'Строгий'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final mode in modes)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF0B1119),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: mode == active
                      ? const Color(0xFF50717B)
                      : const Color(0xFF29343F),
                ),
              ),
              child: Text(
                mode,
                style: TextStyle(
                  fontSize: 11,
                  color: mode == active
                      ? KpaxSpaceTokens.accent
                      : KpaxSpaceTokens.secondary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
