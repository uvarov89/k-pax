import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/features/kpax_space/kpax_space_catalog.dart';
import 'package:pulse_vpn/features/kpax_space/kpax_space_html_data.dart';
import 'package:pulse_vpn/features/kpax_space/kpax_space_ui.dart';

void main() {
  test('HTML data contains exactly the 19 Full-Review screens', () {
    expect(kKpaxHtmlScreensRu.keys.toSet(), {
      for (final id in KpaxSpacePageId.values) id.name,
    });
    expect(kKpaxHtmlScreensRu.length, 19);
  });

  testWidgets('HTML settings and nested routes stay in one shell', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: KpaxSpaceUi(
          data: const KpaxSpaceData(isAndroid: true),
          actions: KpaxSpaceActions(
            onPrimary: () {},
            onSelectLocation: (_) {},
            onRefreshLocations: () {},
          ),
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
    await t.ensureVisible(find.text('Параметры соединения').last);
    await t.tap(find.text('Параметры соединения').last);
    await t.pumpAndSettle();
    expect(find.text('Управление сетью'), findsOneWidget);
    final dnsRoute = find.text('DNS Shield');
    expect(dnsRoute, findsWidgets);
    await t.ensureVisible(dnsRoute.last);
    await t.tap(dnsRoute.last);
    await t.pumpAndSettle();
    expect(find.text('Доверенные сети и блокировка доменов'), findsOneWidget);

    // Still one shell — bottom nav remains (HTML footer).
    expect(find.text('Главная'), findsWidgets);
    expect(find.byType(Navigator), findsOneWidget);
  });

  testWidgets('account routes open catalog pages not Material routes', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: KpaxSpaceUi(
          data: const KpaxSpaceData(),
          actions: KpaxSpaceActions(
            onPrimary: () {},
            onSelectLocation: (_) {},
            onRefreshLocations: () {},
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Аккаунт'));
    await t.pumpAndSettle();
    expect(find.text('Ваш аккаунт'), findsOneWidget);
    await t.ensureVisible(find.text('Статистика'));
    await t.tap(find.text('Статистика'));
    await t.pumpAndSettle();
    expect(find.text('Статистика'), findsWidgets);
    expect(find.text('Текущее соединение'), findsOneWidget);
    expect(find.text('Получено'), findsOneWidget);
    await t.tap(find.byTooltip('Назад'));
    await t.pumpAndSettle();
    expect(find.text('Ваш аккаунт'), findsOneWidget);
  });
}
