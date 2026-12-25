import 'package:pulse_vpn/features/connection/widgets/pro_settings_sheet.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:pulse_vpn/app/brand/app_brand.dart';
import 'package:pulse_vpn/core/models/app_settings.dart';
import 'package:pulse_vpn/core/models/connection_models.dart';
import 'package:pulse_vpn/core/models/server_location.dart';
import 'package:pulse_vpn/core/models/split_tunnel.dart';
import 'package:pulse_vpn/core/state/vpn_controller.dart';
import 'package:pulse_vpn/features/account/account_screen.dart';
import 'package:pulse_vpn/features/home/onboarding_screen.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pulse_vpn/features/kpax_space/kpax_space_catalog.dart';
import 'package:pulse_vpn/features/kpax_space/kpax_space_ui.dart';
import 'package:pulse_vpn/features/paywall/paywall_screen.dart';
import 'package:pulse_vpn/features/kpax_space/kpax_space_home_details.dart';
import 'package:pulse_vpn/features/settings/app_update_prompt.dart';
import 'package:pulse_vpn/features/settings/dns_shield_screen.dart';
import 'package:pulse_vpn/features/settings/split_tunnel_screen.dart';
import 'package:pulse_vpn/features/settings/windows_split_screen.dart';
import 'package:pulse_vpn/core/security/dns_shield_policy.dart';

class KpaxSpaceScreen extends StatefulWidget {
  const KpaxSpaceScreen({super.key});

  @override
  State<KpaxSpaceScreen> createState() => _KpaxSpaceScreenState();
}

class _KpaxSpaceScreenState extends State<KpaxSpaceScreen> {
  VpnController? _bound;
  String _versionLabel = '';
  ValueChanged<KpaxSpacePageId>? _goPage;
  final _loginEmail = TextEditingController();
  final _subscriptionLink = TextEditingController();
  final _loginCode = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await OnboardingScreen.showIfNeeded(context);
      if (!mounted) return;
      checkForAppUpdate(context, manual: false);
      final controller = context.read<VpnController>();
      _bound = controller;
      controller.addListener(_onControllerFlash);
      _onControllerFlash();
      try {
        final info = await PackageInfo.fromPlatform();
        if (!mounted) return;
        setState(() {
          _versionLabel = info.buildNumber.isEmpty
              ? info.version
              : '${info.version} (${info.buildNumber})';
        });
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _bound?.removeListener(_onControllerFlash);
    _loginEmail.dispose();
    _subscriptionLink.dispose();
    _loginCode.dispose();
    super.dispose();
  }

  void _onControllerFlash() {
    final controller = _bound;
    if (controller == null || !mounted) return;
    final flash = controller.takeUiFlash();
    if (flash == null) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(flash.message)));
    if (flash.openAccount) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_openAccountDetails());
      });
    }
  }

  Future<void> _openAccountDetails() {
    final go = _goPage;
    if (go != null) {
      go(KpaxSpacePageId.login);
      return Future<void>.value();
    }
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Theme(
          data: KpaxSpaceTokens.theme,
          child: const AccountScreen(),
        ),
      ),
    );
  }

  Widget _loginExtra(VpnController controller) {
    final s = controller.strings;
    final subs = controller.subscriptions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (controller.isLoginWaiting) ...[
          Text(
            controller.loginChannel == 'telegram'
                ? s.waitingTelegramConfirm
                : s.waitingEmailConfirm,
            style: const TextStyle(
              color: KpaxSpaceTokens.secondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          if ((controller.loginHint ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              controller.loginHint!,
              style: const TextStyle(
                color: KpaxSpaceTokens.secondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
          if (controller.loginChannel == 'email') ...[
            const SizedBox(height: 12),
            TextField(
              controller: _loginCode,
              keyboardType: TextInputType.number,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                hintText: s.loginCodeHint,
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
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => unawaited(controller.submitLoginCode(_loginCode.text)),
              child: Text(s.confirmLoginCode),
            ),
          ],
          if (controller.loginChannel == 'telegram' &&
              (controller.loginBotUrl ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => launchUrl(
                Uri.parse(controller.loginBotUrl!),
                mode: LaunchMode.externalApplication,
              ),
              child: Text(s.openBotConfirm),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () {
              controller.cancelLogin();
              _loginCode.clear();
            },
            child: Text(s.cancelLogin),
          ),
          const SizedBox(height: 16),
        ],
        if (controller.linkError != null) ...[
          Text(
            controller.linkError!,
            style: const TextStyle(color: Color(0xFFFFC1CC), fontSize: 13),
          ),
          const SizedBox(height: 12),
        ],
        if (subs.isNotEmpty) ...[
          for (final item in subs)
            KpaxSpaceRow(
              title: controller.subscriptionLabel(item),
              subtitle: item.url == controller.subscriptionUrl
                  ? (s.isRu ? 'Текущая' : 'Current')
                  : '',
              showChevron: false,
            ),
        ] else
          Text(
            s.isRu
                ? 'Пока нет сохранённых подписок.'
                : 'No saved subscriptions yet.',
            style: const TextStyle(
              color: KpaxSpaceTokens.secondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
      ],
    );
  }

  void _openPaywallInShell({bool fromExpired = false}) {
    final go = _goPage;
    if (go != null) {
      go(KpaxSpacePageId.paywall);
      return;
    }
    unawaited(openPaywall(context, fromExpired: fromExpired));
  }

  Future<void> _onPrimaryPressed(VpnController controller) async {
    if (controller.connectionState == VpnConnectionState.disconnecting) return;
    if (controller.accessExpired && !controller.isLoginWaiting) {
      _openPaywallInShell(fromExpired: true);
      return;
    }
    if (controller.needsLink) {
      final go = _goPage;
      if (go != null) {
        go(KpaxSpacePageId.login);
        return;
      }
      await _openAccountDetails();
      return;
    }
    if (controller.isConnected || controller.isBusy) {
      await controller.toggleConnection();
      return;
    }
    final ok = await controller.connect();
    if (!mounted) return;
    if (!ok && controller.isKPaxSubscription) {
      _openPaywallInShell(fromExpired: true);
      return;
    }
    // Surface connection failures instead of appearing as a no-op.
    if (controller.connectionState == VpnConnectionState.error) {
      final msg = controller.errorMessage?.trim();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            (msg == null || msg.isEmpty)
                ? (controller.strings.isRu
                      ? 'Не удалось подключиться'
                      : 'Could not connect')
                : msg,
          ),
        ),
      );
    }
  }

  Future<void> _selectLocation(VpnController controller, String id) async {
    final location = controller.locations.firstWhere(
      (item) => item.id == id,
      orElse: () => ServerLocation.auto,
    );
    await controller.selectLocation(location);
  }

  Future<void> _confirmLogout(VpnController controller) async {
    final s = controller.strings;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.isRu ? 'Выйти из аккаунта?' : 'Sign out?'),
        content: Text(
          s.isRu
              ? 'VPN отключится. Сохранённые данные аккаунта будут удалены с этого устройства.'
              : 'VPN will disconnect and remove account data from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(s.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.isRu ? 'Выйти' : 'Sign out'),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await controller.forgetSubscriptionLink();
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Не удалось завершить выход. Повторите попытку.'),
          ),
        );
      }
    }
  }

  Future<void> _openDevices(VpnController controller) async {
    unawaited(controller.loadDevices());
    final s = controller.strings;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: false,
      isScrollControlled: true,
      backgroundColor: KpaxSpaceTokens.background,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: Consumer<VpnController>(
              builder: (context, c, _) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Устройства',
                    style: TextStyle(
                      fontFamily: KpaxSpaceTokens.font,
                      fontSize: 30,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.8,
                      color: KpaxSpaceTokens.foreground,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.devicesHint,
                    style: const TextStyle(
                      fontFamily: KpaxSpaceTokens.font,
                      color: KpaxSpaceTokens.secondary,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (c.isLoadingDevices)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(
                          color: KpaxSpaceTokens.accent,
                          strokeWidth: 1.6,
                        ),
                      ),
                    )
                  else if (c.devicesError != null)
                    Text(
                      c.devicesError!,
                      style: const TextStyle(
                        fontFamily: KpaxSpaceTokens.font,
                        color: KpaxSpaceTokens.error,
                      ),
                    )
                  else if (c.devices.isEmpty)
                    Text(
                      s.devicesEmpty,
                      style: const TextStyle(
                        fontFamily: KpaxSpaceTokens.font,
                        color: KpaxSpaceTokens.secondary,
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: c.devices.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final device = c.devices[index];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              device.label.isEmpty ? s.devices : device.label,
                              style: const TextStyle(
                                fontFamily: KpaxSpaceTokens.font,
                                color: KpaxSpaceTokens.foreground,
                              ),
                            ),
                            subtitle: Text(
                              device.detail,
                              style: const TextStyle(
                                fontFamily: KpaxSpaceTokens.font,
                                color: KpaxSpaceTokens.secondary,
                                fontSize: 13,
                              ),
                            ),
                            trailing: TextButton(
                              onPressed: c.removingDeviceIds.contains(device.id)
                                  ? null
                                  : () async {
                                      final ok = await showDialog<bool>(
                                        context: context,
                                        builder: (context) => AlertDialog(
                                          title: Text(s.devicesKick),
                                          content: Text(device.label),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(context, false),
                                              child: Text(s.cancel),
                                            ),
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(context, true),
                                              child: Text(s.devicesKick),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (ok != true) return;
                                      final kicked = await c.kickDevice(
                                        device.id,
                                      );
                                      if (!mounted) return;
                                      ScaffoldMessenger.of(
                                        this.context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            kicked
                                                ? s.devicesKicked
                                                : s.devicesLoadFailed,
                                          ),
                                        ),
                                      );
                                    },
                              child: Text(s.devicesKick),
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 20),
                  KpaxSpaceButton(
                    label: s.devicesRefresh,
                    onPressed: c.isLoadingDevices ? null : c.loadDevices,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _openSupport() async {
    final channel = AppBrand.current.channelUrl;
    final uri = channel != null
        ? Uri.parse(channel)
        : Uri(scheme: 'mailto', path: AppBrand.current.supportEmail);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _showLanguagePicker(VpnController controller) async {
    final current = controller.appSettings.language;
    final choice = await showModalBottomSheet<AppLanguage>(
      context: context,
      backgroundColor: KpaxSpaceTokens.background,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          children: [
            const Text(
              'Язык',
              style: TextStyle(
                fontFamily: KpaxSpaceTokens.font,
                fontSize: 30,
                height: 1.25,
                fontWeight: FontWeight.w700,
                letterSpacing: -.8,
                color: KpaxSpaceTokens.foreground,
              ),
            ),
            const SizedBox(height: 20),
            for (final language in AppLanguage.values) ...[
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  language.nativeName,
                  style: const TextStyle(
                    fontFamily: KpaxSpaceTokens.font,
                    color: KpaxSpaceTokens.foreground,
                  ),
                ),
                trailing: Icon(
                  current == language
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: current == language
                      ? KpaxSpaceTokens.accent
                      : KpaxSpaceTokens.foreground,
                ),
                onTap: () => Navigator.pop(context, language),
              ),
            ],
            const Divider(height: 1),
          ],
        ),
      ),
    );
    if (choice == null || choice == current) return;
    await controller.updateAppSettings(
      controller.appSettings.copyWith(language: choice),
    );
  }

  Future<void> _openSplitTunnel(VpnController controller) async {
    if (kIsWeb) return;
    final go = _goPage;
    if (go != null) {
      go(KpaxSpacePageId.split);
      return;
    }
    final platform = Theme.of(context).platform;
    if (platform == TargetPlatform.windows) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => Theme(
            data: KpaxSpaceTokens.theme,
            child: const WindowsSplitScreen(),
          ),
        ),
      );
      return;
    }
    if (platform == TargetPlatform.android) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => Theme(
            data: KpaxSpaceTokens.theme,
            child: const SplitTunnelScreen(),
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          controller.strings.isRu
              ? 'Раздельное туннелирование недоступно на этой платформе'
              : 'Split tunneling is unavailable on this platform',
        ),
      ),
    );
  }

  Future<void> _openAlwaysOn(VpnController controller) async {
    final ru = controller.strings.isRu;
    if (!kIsWeb && Platform.isAndroid) {
      try {
        await const MethodChannel('kpax/android')
            .invokeMethod<bool>('openVpnSettings');
        return;
      } catch (_) {}
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => Theme(
        data: KpaxSpaceTokens.theme,
        child: AlertDialog(
          title: const Text('Always-on VPN'),
          content: Text(
            ru
                ? 'Откройте системные настройки VPN устройства и включите Always-on для K-Pax.'
                : 'Open the device VPN settings and enable Always-on for K-Pax.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(ru ? 'Понятно' : 'Got it'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _quitWindows(VpnController controller) async {
    if (controller.connectionState != VpnConnectionState.disconnected &&
        controller.connectionState != VpnConnectionState.disconnecting) {
      await controller.disconnect();
    }
    // Windows close-to-tray: SystemNavigator.pop() only hides. Native quit exits.
    const channel = MethodChannel('kpax/window');
    try {
      await channel.invokeMethod<void>('quit');
    } catch (_) {
      exit(0);
    }
  }

  KpaxSpacePhase _phaseFor(VpnController controller) {
    if (controller.accessExpired && !controller.isLoginWaiting) {
      return KpaxSpacePhase.expired;
    }
    return switch (controller.connectionState) {
      VpnConnectionState.disconnected => KpaxSpacePhase.disconnected,
      VpnConnectionState.connecting => KpaxSpacePhase.connecting,
      VpnConnectionState.connected => KpaxSpacePhase.connected,
      VpnConnectionState.disconnecting => KpaxSpacePhase.disconnecting,
      VpnConnectionState.error => KpaxSpacePhase.error,
    };
  }

  String _profileSubtitle(VpnController controller) {
    if (controller.isLoginWaiting) {
      return controller.loginChannel == 'telegram'
          ? controller.strings.waitingTelegramConfirm
          : controller.strings.waitingEmailConfirm;
    }
    if (controller.needsLink) return 'Вход по почте';
    return 'Вход по почте';
  }

  String _subscriptionLabel(VpnController controller) {
    if (controller.hasAccess)
      return controller.strings.isRu
          ? 'Подписка активна'
          : 'Subscription active';
    if (controller.accessExpired) {
      return controller.strings.isRu
          ? 'Доступ закончился'
          : 'Subscription expired';
    }
    if (controller.subscriptionLoadFailed) {
      return controller.strings.isRu
          ? 'Не удалось проверить подписку'
          : 'Could not check subscription';
    }
    if (controller.isKPaxSubscription && !controller.isLoginWaiting) {
      return controller.strings.isRu
          ? 'Проверяем подписку…'
          : 'Checking subscription…';
    }
    return controller.strings.isRu
        ? 'Нет активной подписки'
        : 'No active subscription';
  }

  String _subscriptionDetail(VpnController controller) {
    if (controller.hasAccess) {
      return controller.strings.isRu ? 'два устройства' : '2 devices';
    }
    if (controller.isLoginWaiting) {
      return controller.strings.isRu
          ? 'Подтвердите вход, чтобы восстановить доступ'
          : 'Confirm sign in to restore access';
    }
    if (controller.needsLink) {
      return controller.strings.isRu
          ? 'Войдите по почте, чтобы получить доступ'
          : 'Sign in by email to get access';
    }
    if (controller.subscriptionLoadFailed) {
      return controller.strings.subscriptionNetworkFailed;
    }
    if (controller.isKPaxSubscription && !controller.accessExpired) {
      return controller.strings.isRu
          ? 'Связываемся с сервером'
          : 'Contacting the server';
    }
    return controller.strings.isRu
        ? 'Продлите подписку, чтобы продолжить'
        : 'Renew your subscription to continue';
  }

  String _locationSubtitle(VpnController controller) {
    if (controller.locationMode == LocationMode.auto ||
        controller.selectedLocation.isAuto) {
      final active = controller.connectedNode?.countryName ?? '';
      return active.isNotEmpty ? active : controller.strings.bestServerAuto;
    }
    return controller.effectiveLocation.nameRu;
  }

  List<KpaxSpaceLocation> _locationsFor(VpnController controller) {
    return controller.locations.map((location) {
      final subtitle = location.isAuto
          ? 'Подберём доступный сервер'
          : location.latencyMs >= 0
          ? '${location.latencyMs} ms'
          : '';
      return KpaxSpaceLocation(
        id: location.id,
        name: location.isAuto ? controller.strings.auto : location.nameRu,
        countryCode: location.countryCode,
        subtitle: subtitle,
        isAuto: location.isAuto,
      );
    }).toList();
  }

  String _locationsError(VpnController controller) {
    if (controller.needsLink) return controller.strings.openProfileForAccess;
    if (controller.subscriptionLoadFailed) {
      return controller.strings.subscriptionNetworkFailed;
    }
    return controller.linkError ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<VpnController>();
    final phase = _phaseFor(controller);
    final account = controller.account;
    final signedIn =
        controller.subscriptionUrl != null ||
        account.userId.isNotEmpty ||
        controller.isLoginWaiting;
    final selectedLocationId =
        controller.locationMode == LocationMode.auto ||
            controller.selectedLocation.isAuto
        ? ServerLocation.auto.id
        : controller.selectedLocation.id;
    final language = controller.appSettings.language.nativeName;
    final data = KpaxSpaceData(
      phase: phase,
      primaryEnabled:
          controller.connectionState != VpnConnectionState.disconnecting,
      locations: _locationsFor(controller),
      selectedLocationId: selectedLocationId,
      locationLabel: selectedLocationId == ServerLocation.auto.id
          ? controller.strings.auto
          : controller.selectedLocation.nameRu,
      activeCountry: _locationSubtitle(controller),
      refreshing: controller.isRefreshingServers,
      locationsError: _locationsError(controller),
      connectionError: controller.connectionState == VpnConnectionState.error
          ? controller.statusLine
          : '',
      signedIn: signedIn,
      profileLabel:
          account.userId.isNotEmpty &&
              !account.userId.startsWith('u_') &&
              controller.isKPaxSubscription
          ? account.userId
          : 'Ваш профиль',
      profileSubtitle: _profileSubtitle(controller),
      hasAccess: controller.hasAccess,
      subscriptionLabel: _subscriptionLabel(controller),
      subscriptionDetail: _subscriptionDetail(controller),
      priceLabel: signedIn || phase == KpaxSpacePhase.expired
          ? '${AppBrand.current.priceRub} ₽ / 30 дней'
          : '',
      autoConnect: controller.appSettings.autoConnectOnLaunch,
      autoConnectWifi: controller.appSettings.autoConnectOnWifi,
      autoConnectMobile: controller.appSettings.autoConnectOnMobile,
      launchAtLogin: controller.appSettings.launchAtLogin,
      rememberLastCountry: controller.appSettings.rememberLastCountry,
      diagnosticsEnabled: controller.appSettings.diagnosticsEnabled,
      notifications: controller.appSettings.notificationsEnabled,
      language: language,
      english: !controller.strings.isRu,
      isWindows: !kIsWeb && Platform.isWindows,
      isAndroid: !kIsWeb && Platform.isAndroid,
      statusLabel: controller.strings.isRu ? '' : controller.statusLine,
      primaryLabel: controller.strings.isRu ? '' : controller.isBusy
          ? controller.strings.cancel
          : controller.isConnected
          ? controller.strings.disconnect
          : phase == KpaxSpacePhase.expired
          ? (controller.strings.isRu
                ? 'Продлить подписку'
                : 'Renew subscription')
          : controller.strings.connect,
      splitSubtitle: controller.strings.splitSubtitle(
        switch (controller.appSettings.splitTunnelMode) {
          SplitTunnelMode.allApps => controller.strings.splitModeAll,
          SplitTunnelMode.excludeSelected =>
            controller.strings.splitModeExclude,
          SplitTunnelMode.includeOnly => controller.strings.splitModeInclude,
        },
        controller.appSettings.splitTunnelPackages.length,
      ),
    );

    // Navigation stays inside the HTML catalog. These callbacks only run live
    // actions (auth, pay, platform settings) — they must not open a second UI tree.
    final actions = KpaxSpaceActions(
      onPrimary: () => _onPrimaryPressed(controller),
      onSelectLocation: (id) => _selectLocation(controller, id),
      onRefreshLocations: controller.refreshServers,
      onRenew: () =>
          _openPaywallInShell(fromExpired: phase == KpaxSpacePhase.expired),
      onProfile: () {
        final go = _goPage;
        if (go != null) {
          go(KpaxSpacePageId.login);
          return;
        }
        unawaited(_openAccountDetails());
      },
      onNetwork: () async {
        await controller.setUserMode(AppUserMode.pro);
        _goPage?.call(KpaxSpacePageId.pro);
      },
      onSupport: _openSupport,
      onLogout: signedIn ? () => _confirmLogout(controller) : null,
      onAutoConnect: (value) => controller.updateAppSettings(
        controller.appSettings.copyWith(autoConnectOnLaunch: value),
      ),
      onAutoConnectWifi: (value) => controller.updateAppSettings(
        controller.appSettings.copyWith(autoConnectOnWifi: value),
      ),
      onAutoConnectMobile: (value) => controller.updateAppSettings(
        controller.appSettings.copyWith(autoConnectOnMobile: value),
      ),
      onLaunchAtLogin: (value) => controller.updateAppSettings(
        controller.appSettings.copyWith(launchAtLogin: value),
      ),
      onRememberLastCountry: (value) => controller.updateAppSettings(
        controller.appSettings.copyWith(rememberLastCountry: value),
      ),
      onDiagnosticsEnabled: (value) => controller.updateAppSettings(
        controller.appSettings.copyWith(diagnosticsEnabled: value),
      ),
      onNotifications: (value) => controller.updateAppSettings(
        controller.appSettings.copyWith(notificationsEnabled: value),
      ),
      onSplitTunnel: () => _openSplitTunnel(controller),
      onAlwaysOn: () => _openAlwaysOn(controller),
      onLanguage: () => _showLanguagePicker(controller),
      onQuit: (!kIsWeb && Platform.isWindows)
          ? () => _quitWindows(controller)
          : null,
    );

    String fmtBytes(int n) {
      if (n >= 1024 * 1024) {
        return '${(n / (1024 * 1024)).toStringAsFixed(0)} МБ';
      }
      if (n >= 1024) return '${(n / 1024).toStringAsFixed(0)} КБ';
      return '$n Б';
    }

    // All 19 HTML screens live in the space shell (tabs + catalog stack).
    final child = KpaxSpaceUi(
      data: data,
      actions: actions,
      homeDetails: KpaxSpaceHomeDetails(
        onAccount: () {
          final go = _goPage;
          if (go != null) {
            go(KpaxSpacePageId.login);
            return;
          }
          unawaited(_openAccountDetails());
        },
      ),
      catalogBindings: (go) {
        _goPage = go;
        final settings = controller.appSettings;
        final dnsIdx = controller.proSettings.dnsShieldModeIndex.clamp(
          0,
          DnsShieldMode.values.length - 1,
        );
        final dnsLabel = switch (DnsShieldMode.values[dnsIdx]) {
          DnsShieldMode.off => 'Выключен',
          DnsShieldMode.standard => 'Стандартный',
          DnsShieldMode.strict => 'Строгий',
        };
        return KpaxSpaceCatalogBindings(
          data: data,
          actions: actions,
          go: go,
          sessionLabel: controller.sessionLabel,
          trafficDown: fmtBytes(controller.downloadBytesTotal),
          trafficUp: fmtBytes(controller.uploadBytesTotal),
          versionLabel: _versionLabel,
          referralLink: controller.account.referralCode.isEmpty
              ? ''
              : controller.account.referralLink,
          deviceRows: controller.devices
              .map(
                (device) => (
                  device.label.isEmpty ? device.id : device.label,
                  device.online
                      ? (controller.strings.isRu ? 'Активно' : 'Active')
                      : (device.detail.isEmpty
                            ? (controller.strings.isRu
                                  ? 'Последняя активность'
                                  : 'Last seen')
                            : device.detail),
                ),
              )
              .toList(),
          dnsModeLabel: dnsLabel,
          priceLabel: '${AppBrand.current.priceRub} ₽',
          periodLabel: controller.strings.isRu ? '30 дней' : '30 days',
          splitModeLabel: switch (settings.splitTunnelMode) {
            SplitTunnelMode.allApps => controller.strings.splitModeAll,
            SplitTunnelMode.excludeSelected =>
              controller.strings.splitModeExclude,
            SplitTunnelMode.includeOnly => controller.strings.splitModeInclude,
          },
          onCopyReferral: controller.account.referralCode.isEmpty
              ? null
              : () {
                  Clipboard.setData(
                    ClipboardData(text: controller.account.referralLink),
                  );
                },
          onOpenSystemVpn: () => _openAlwaysOn(controller),
          onCheckUpdate: () => checkForAppUpdate(context, manual: true),
          onPay: () => go(KpaxSpacePageId.paywall),
          onVerifyPayment: () => controller.reloadSubscription(),
          onProbeNodes: () => controller.runNodeProbe(),
          onRemoveDevice: signedIn
              ? () => _openDevices(controller)
              : () => go(KpaxSpacePageId.login),
          onRefreshDevices: signedIn ? () => controller.loadDevices() : null,
          loginEmailController: _loginEmail,
          subscriptionLinkController: _subscriptionLink,
          loginCodeController: _loginCode,
          onLoginEmail: () {
            final raw = _loginEmail.text.trim();
            if (raw.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    controller.strings.isRu
                        ? 'Укажите почту'
                        : 'Enter an email',
                  ),
                ),
              );
              return;
            }
            unawaited(controller.submitSubscriptionLink(raw));
          },
          onLoginTelegram: () {
            if (!AppBrand.current.allowsTelegram) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(controller.strings.emailOnlyContact)),
              );
              return;
            }
            final raw = _loginEmail.text.trim();
            final looksNick = raw.startsWith('@') ||
                (raw.isNotEmpty && !raw.contains('@') && !raw.contains('.'));
            if (!looksNick) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    controller.strings.isRu
                        ? 'Введите @ник Telegram в поле выше'
                        : 'Enter a Telegram @nick in the field above',
                  ),
                ),
              );
              return;
            }
            unawaited(controller.submitSubscriptionLink(raw));
          },
          onAddSubscription: () {
            final raw = _subscriptionLink.text.trim();
            if (raw.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    controller.strings.isRu
                        ? 'Вставьте ссылку подписки'
                        : 'Paste a subscription link',
                  ),
                ),
              );
              return;
            }
            unawaited(controller.submitSubscriptionLink(raw));
          },
          onConfirmLoginCode: () {
            unawaited(controller.submitLoginCode(_loginCode.text));
          },
          onCancelLogin: () {
            controller.cancelLogin();
            _loginCode.clear();
          },
          loginExtra: _loginExtra(controller),
          // Live controls — never stack a second Material route on top.
          // Login stays on the HTML catalog (not AccountScreen cards).
          liveBodyFor: (id) => switch (id) {
            KpaxSpacePageId.pro => Theme(
              data: KpaxSpaceTokens.theme,
              child: ProSettingsSheet(
                embeddedInShell: true,
                onOpenDns: () => go(KpaxSpacePageId.dns),
                onOpenSplit: () => go(KpaxSpacePageId.split),
                onOpenPaywall: () => go(KpaxSpacePageId.paywall),
              ),
            ),
            KpaxSpacePageId.paywall => Theme(
              data: KpaxSpaceTokens.theme,
              child: PaywallScreen(
                embeddedInShell: true,
                fromExpired: phase == KpaxSpacePhase.expired,
              ),
            ),
            KpaxSpacePageId.dns => Theme(
              data: KpaxSpaceTokens.theme,
              child: const DnsShieldScreen(embeddedInShell: true),
            ),
            KpaxSpacePageId.split => Theme(
              data: KpaxSpaceTokens.theme,
              child: (!kIsWeb && Platform.isAndroid)
                  ? const SplitTunnelScreen(embeddedInShell: true)
                  : const WindowsSplitScreen(embeddedInShell: true),
            ),
            _ => null,
          },
        );
      },
    );
    if (!kIsWeb && Platform.isWindows) {
      return ColoredBox(
        color: KpaxSpaceTokens.background,
        child: Center(child: child),
      );
    }
    return child;
  }
}
