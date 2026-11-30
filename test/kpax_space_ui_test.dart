import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/features/kpax_space/kpax_space_ui.dart';

void main() {
  KpaxSpaceActions actions({
    VoidCallback? primary,
    ValueChanged<String>? select,
  }) => KpaxSpaceActions(
    onPrimary: primary ?? () {},
    onSelectLocation: select ?? (_) {},
    onRefreshLocations: () {},
    onRenew: () {},
    onProfile: () {},
    onDevices: () {},
    onInvite: () {},
    onSupport: () {},
    onLogout: () {},
    onAutoConnect: (_) {},
    onNotifications: (_) {},
    onSplitTunnel: () {},
    onLanguage: () {},
    onDiagnostics: () {},
    onAbout: () {},
  );
  Future<void> pump(
    WidgetTester tester,
    KpaxSpaceData data, {
    KpaxSpaceActions? callbacks,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: KpaxSpaceUi(data: data, actions: callbacks ?? actions()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'disconnected does not claim protection; primary invokes callback',
    (tester) async {
      var calls = 0;
      await pump(
        tester,
        const KpaxSpaceData(),
        callbacks: actions(primary: () => calls++),
      );
      expect(find.text('Соединение защищено'), findsNothing);
      await tester.tap(find.byType(KpaxSpacePower));
      expect(calls, 1);
    },
  );
  testWidgets('error shows retry; no protected label', (tester) async {
    await pump(
      tester,
      const KpaxSpaceData(
        phase: KpaxSpacePhase.error,
        connectionError: 'Сервер недоступен',
      ),
    );
    expect(find.text('Сервер недоступен'), findsOneWidget);
    expect(find.text('Соединение защищено'), findsNothing);
    expect(find.text('Повторить'), findsOneWidget);
  });
  testWidgets('server selection uses stable ID', (tester) async {
    String? selected;
    await pump(
      tester,
      const KpaxSpaceData(
        locations: [
          KpaxSpaceLocation(
            id: 'de-unique',
            name: 'Германия',
            countryCode: 'DE',
          ),
        ],
      ),
      callbacks: actions(select: (id) => selected = id),
    );
    await tester.tap(find.text('Серверы'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Германия'));
    expect(selected, 'de-unique');
  });
  testWidgets('settings back preserves account tab', (tester) async {
    await pump(tester, const KpaxSpaceData(signedIn: true));
    await tester.tap(find.text('Аккаунт'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Настройки'));
    await tester.pumpAndSettle();
    expect(find.text('Все параметры на своих местах'), findsOneWidget);
    await tester.ensureVisible(find.text('Параметры соединения').last);
    expect(find.text('Параметры соединения'), findsWidgets);
    await tester.tap(find.byTooltip('Назад'));
    await tester.pumpAndSettle();
    expect(find.text('Ваш аккаунт'), findsOneWidget);
  });
  testWidgets('short viewport and enlarged text do not overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 690);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: KpaxSpaceUi(
          data: const KpaxSpaceData(phase: KpaxSpacePhase.error),
          actions: actions(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
