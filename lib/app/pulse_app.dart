import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:pulse_vpn/app/brand/app_brand.dart';
import 'package:pulse_vpn/app/theme/nord_signal_theme.dart';
import 'package:pulse_vpn/app/theme/xplm_colors.dart';
import 'package:pulse_vpn/core/models/app_settings.dart';
import 'package:pulse_vpn/core/services/deep_link_service.dart';
import 'package:pulse_vpn/core/services/network_auto_connect.dart';
import 'package:pulse_vpn/core/state/vpn_controller.dart';
import 'package:pulse_vpn/features/home/home_screen.dart';
import 'package:pulse_vpn/features/shell/xplm_shell.dart';
import 'package:pulse_vpn/features/xplm/widgets/xplm_ping_scope.dart';

class PulseApp extends StatefulWidget {
  const PulseApp({super.key, required this.controller});

  final VpnController controller;

  @override
  State<PulseApp> createState() => _PulseAppState();
}

class _PulseAppState extends State<PulseApp> with WidgetsBindingObserver {
  DeepLinkService? _deepLinks;
  NetworkAutoConnect? _networkAuto;
  bool _sawBackground = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bindTray();
    _deepLinks = DeepLinkService(widget.controller);
    _networkAuto = NetworkAutoConnect(widget.controller);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(widget.controller.maybeAutoRefreshSubscription());
      widget.controller.maybeAutoConnect();
      _deepLinks?.start();
      // Skip platform plugins under `flutter test` (no EventChannel impl).
      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        _networkAuto?.start();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _sawBackground = true;
      return;
    }
    if (state != AppLifecycleState.resumed || !_sawBackground) return;
    _sawBackground = false;
    unawaited(
      widget.controller.maybeAutoRefreshSubscription(
        trigger: SoftAutoRefreshTrigger.resume,
      ),
    );
    // Sleep/resume → serialized SoftProbe / reconnect gate (roadmap B3).
    unawaited(widget.controller.onConnectivityRestored());
  }

  void _bindTray() {
    if (kIsWeb || !Platform.isWindows) return;
    const channel = MethodChannel('kpax/window');
    channel.setMethodCallHandler((call) async {
      if (call.method == 'trayToggle') {
        await widget.controller.toggleConnection();
      }
    });
    widget.controller.addListener(_pushTrayState);
    _pushTrayState();
  }

  void _pushTrayState() {
    if (kIsWeb || !Platform.isWindows) return;
    final controller = widget.controller;
    final state = controller.isBusy
        ? 'busy'
        : controller.isConnected
        ? 'connected'
        : 'disconnected';
    const MethodChannel(
      'kpax/window',
    ).invokeMethod<void>('setTrayState', state).catchError((_) {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_pushTrayState);
    _deepLinks?.dispose();
    _networkAuto?.dispose();
    super.dispose();
  }

  ThemeData _themeForWindow(ThemeData theme) {
    if (kIsWeb || !Platform.isWindows || AppBrand.current.isXplm) {
      return theme;
    }
    return theme.copyWith(
      visualDensity: VisualDensity.compact,
      appBarTheme: theme.appBarTheme.copyWith(
        toolbarHeight: 48,
        titleSpacing: 0,
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.all(8),
          minimumSize: const Size(40, 40),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
      listTileTheme: const ListTileThemeData(
        visualDensity: VisualDensity.compact,
        minVerticalPadding: 8,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final brand = AppBrand.current;
    // Dark only for all brands (theme switcher removed).
    const isLight = false;
    return ChangeNotifierProvider.value(
      value: widget.controller,
      child: MaterialApp(
        title: brand.appName,
        debugShowCheckedModeBanner: false,
        scrollBehavior: brand.isXplm ? const XplmScrollBehavior() : null,
        theme: _themeForWindow(
          NordSignalTheme.forPreference(AppThemePreference.dark),
        ),
        builder: (context, child) {
          final navBarColor = brand.isXplm
              ? XplmColors.paper
              : (isLight ? NordColors.lightBgBottom : NordColors.bgBottom);
          final overlay = SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: isLight
                ? Brightness.dark
                : Brightness.light,
            systemNavigationBarColor: navBarColor,
            systemNavigationBarIconBrightness: isLight
                ? Brightness.dark
                : Brightness.light,
          );
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: overlay,
            child: brand.isXplm
                ? XplmPingScope(
                    controller: widget.controller,
                    child: XplmReferenceViewport(
                      child: child ?? const SizedBox.shrink(),
                    ),
                  )
                : child ?? const SizedBox.shrink(),
          );
        },
        home: brand.isXplm ? const XplmShell() : const HomeScreen(),
      ),
    );
  }
}

/// Keep the mobile X-Plm styling on desktop; mouse-wheel scrolling still works.
class XplmScrollBehavior extends MaterialScrollBehavior {
  const XplmScrollBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}

/// Reference phone canvas for the Windows edition. Android keeps its real safe area.
class XplmReferenceViewport extends StatelessWidget {
  const XplmReferenceViewport({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).platform != TargetPlatform.windows) return child;
    final media = MediaQuery.of(context);
    return ColoredBox(
      color: const Color(0xFF010D1E),
      child: Center(
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: 390,
            height: 844,
            child: MediaQuery(
              data: media.copyWith(
                size: const Size(390, 844),
                padding: const EdgeInsets.only(top: 44),
                viewPadding: const EdgeInsets.only(top: 44),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
