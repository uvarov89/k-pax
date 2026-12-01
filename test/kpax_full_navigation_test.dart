import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/app/brand/app_brand.dart';
import 'package:pulse_vpn/app/theme/kpax_view_colors.dart';
import 'package:pulse_vpn/app/theme/nord_signal_theme.dart';
import 'package:pulse_vpn/features/kpax_space/kpax_space_catalog.dart';
import 'package:pulse_vpn/features/kpax_space/kpax_space_ui.dart';

void main() {
  final actions = KpaxSpaceActions(
    onPrimary: () {},
    onSelectLocation: (_) {},
    onRefreshLocations: () {},
  );

  testWidgets('production screen slots retain form state between tabs', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: KpaxSpaceUi(
          data: const KpaxSpaceData(),
          actions: actions,
          accountBuilder: (_) =>
              const TextField(key: ValueKey('real-account-form')),
          serversBuilder: (_) => const Text('full-country-picker'),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Аккаунт'));
    await t.pump();
    await t.enterText(
      find.byKey(const ValueKey('real-account-form')),
      'draft@example.com',
    );
    await t.tap(find.text('Серверы'));
    await t.pump();
    expect(find.text('full-country-picker'), findsOneWidget);
    await t.tap(find.text('Аккаунт'));
    await t.pump();
    expect(find.text('draft@example.com'), findsOneWidget);
  });

  testWidgets('gear opens HTML-matching in-shell settings', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: KpaxSpaceUi(
          data: const KpaxSpaceData(),
          actions: actions,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Настройки'));
    await t.pumpAndSettle();
    expect(find.text('Все параметры на своих местах'), findsOneWidget);
    expect(find.text('ПОДКЛЮЧЕНИЕ'), findsOneWidget);
    await t.ensureVisible(find.text('РАСШИРЕННЫЕ'));
    expect(find.text('РАСШИРЕННЫЕ'), findsOneWidget);
  });

  testWidgets('login uses HTML catalog (not AccountScreen cards)', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: KpaxSpaceUi(
          data: const KpaxSpaceData(),
          actions: actions,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Аккаунт'));
    await t.pumpAndSettle();
    await t.tap(find.text('Вход и подписки'));
    await t.pumpAndSettle();
    expect(find.text('ВОЙТИ'), findsOneWidget);
    expect(find.text('Получить ссылку для входа'), findsOneWidget);
    expect(find.text('Войти через Telegram'), findsOneWidget);
    expect(find.text('ИМПОРТ ПОДПИСКИ'), findsOneWidget);
    expect(find.text('Войти по почте'), findsNothing);
    expect(find.byTooltip('Назад'), findsOneWidget);
    await t.tap(find.byTooltip('Назад'));
    await t.pumpAndSettle();
    expect(find.text('Доступ и управление'), findsOneWidget);
    expect(find.text('Главная'), findsOneWidget);
  });

  testWidgets('home keeps connection settings row visible', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: KpaxSpaceUi(
          data: const KpaxSpaceData(),
          actions: actions,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Параметры соединения'));
    expect(find.text('Параметры соединения'), findsOneWidget);
    expect(find.text('Протокол · DNS · защита'), findsOneWidget);
  });

  testWidgets('localized shell uses controller labels', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: KpaxSpaceUi(
          data: const KpaxSpaceData(
            english: true,
            statusLabel: 'Disconnected',
            primaryLabel: 'Connect',
          ),
          actions: actions,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Disconnected'), findsOneWidget);
    // Page title + bottom nav both say Home (HTML shell).
    expect(find.text('Home'), findsWidgets);
    expect(find.byTooltip('Settings'), findsOneWidget);
    expect(find.text('Главная'), findsNothing);
  });

  test('brand guard preserves legacy colors for X-Plm', () {
    final pairs = <(Color, Color)>[
      (KpaxViewColors.surface, NordColors.surface),
      (KpaxViewColors.textPrimary, NordColors.textPrimary),
      (KpaxViewColors.accent, NordColors.accent),
      (KpaxViewColors.danger, NordColors.danger),
    ];
    for (final pair in pairs) {
      if (AppBrand.current.isXplm) {
        expect(pair.$1, pair.$2);
      } else {
        expect(pair.$1, isNot(pair.$2));
      }
    }
  });
}
