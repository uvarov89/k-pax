import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'package:pulse_vpn/app/brand/app_brand.dart';
import 'package:pulse_vpn/app/l10n/app_strings.dart';
import 'package:pulse_vpn/core/models/app_settings.dart';
import 'package:pulse_vpn/core/models/connection_models.dart';
import 'package:pulse_vpn/core/models/server_location.dart';
import 'package:pulse_vpn/core/models/subscription.dart';
import 'package:pulse_vpn/core/models/tunnel_node.dart';
import 'package:pulse_vpn/core/services/client_diagnostics.dart';
import 'package:pulse_vpn/core/security/kill_switch_capabilities.dart';
import 'package:pulse_vpn/core/services/settings_repository.dart';
import 'package:pulse_vpn/core/state/reconnect_gate.dart';
import 'package:pulse_vpn/core/services/singbox_vpn_service.dart';
import 'package:pulse_vpn/core/services/subscription_client.dart';
import 'package:pulse_vpn/core/services/subscription_link.dart';
import 'package:pulse_vpn/core/services/tunnel_config.dart';
import 'package:pulse_vpn/core/services/vpn_service.dart';
import 'package:pulse_vpn/core/services/egress_probe.dart';
import 'package:pulse_vpn/core/services/windows_platform.dart';
import 'package:pulse_vpn/core/services/windows_wfp_kill_switch.dart';

enum SubscriptionLinkState { missing, loading, ready, expired, failed }

/// Soft subscription auto-refresh entry points (see [VpnController.maybeAutoRefreshSubscription]).
enum SoftAutoRefreshTrigger { launch, deferred, resume }

class VpnController extends ChangeNotifier {
  VpnController({
    VpnService? service,
    SettingsRepository? repository,
    SubscriptionClient? subscriptions,
    ClientDiagnostics? diagnostics,
  }) : _service = service ?? defaultVpnService(),
       _repository = repository ?? SettingsRepository(),
       _subscriptions = subscriptions ?? SubscriptionClient() {
    _diagnostics = diagnostics ??
        ClientDiagnostics(tokenProvider: () async => subscriptionToken);
  }

  final VpnService _service;
  final SettingsRepository _repository;
  final SubscriptionClient _subscriptions;
  late final ClientDiagnostics _diagnostics;

  /// Sideload / updater failure reports (no secrets).
  ClientDiagnostics get diagnostics => _diagnostics;
  int _loginEpoch = 0;
  bool _disposed = false;
  (int, String)? _pollingLogin;
  int _devicesEpoch = 0;
  int _accountEpoch = 0;
  Future<void> _accountWrites = Future<void>.value();
  Future<void> _persistAccountState() {
    final saved = List<SavedSubscription>.of(subscriptions);
    final url = subscriptionUrl ?? '';
    final user = account;
    final next = _accountWrites.catchError((_) {}).then((_) async {
      await _repository.saveSubscriptions(saved);
      await _repository.saveSubscriptionUrl(url);
      // Skip wiping a real account with empty() while a URL is still active
      // (activate / reload race). Logout clears URL first, so empty saves there.
      if (user.userId.isEmpty &&
          user.referralCode.isEmpty &&
          url.isNotEmpty) {
        return;
      }
      await _repository.saveAccount(user);
    });
    _accountWrites = next;
    return next;
  }

  Future<void> _pendingLoginWrites = Future<void>.value();

  Future<void> _queueLoginWrite(Future<void> Function() action) {
    final next = _pendingLoginWrites.catchError((_) {}).then((_) => action());
    _pendingLoginWrites = next;
    return next;
  }

  AppSettings appSettings = const AppSettings();
  AppUserMode userMode = AppUserMode.simple;
  LocationMode locationMode = LocationMode.auto;
  ServerLocation selectedLocation = ServerLocation.auto;
  ProSettings proSettings = const ProSettings();
  UserAccount account = UserAccount.empty();

  VpnConnectionState connectionState = VpnConnectionState.disconnected;
  String? errorMessage;
  Duration sessionDuration = Duration.zero;
  Map<String, int>? lastProbeResults;
  bool isProbing = false;
  bool isHydrated = false;
  bool isRefreshingServers = false;
  /// First launch soft auto-refresh handled (see [maybeAutoRefreshSubscription]).
  bool _launchAutoRefreshAttempted = false;
  /// Armed when launch skipped/failed offline; consumed by one deferred retry.
  bool _deferredAutoRefreshArmed = false;
  bool _deferredAutoRefreshUsed = false;
  Timer? _deferredAutoRefreshTimer;
  DateTime? _lastSuccessfulSubscriptionRefreshAt;
  static const Duration _autoRefreshCooldown = Duration(minutes: 3);
  static const Duration _deferredAutoRefreshDelay = Duration(seconds: 8);
  /// Longest the native splash waits for the launch subscription fetch.
  static const Duration _hydrateSubscriptionWait = Duration(seconds: 3);
  /// Launch fetch still running after [hydrate] handed over to the UI.
  Future<void>? _startupSubscriptionLoad;
  SubscriptionLinkState linkState = SubscriptionLinkState.missing;
  String? subscriptionUrl;
  String? linkError;
  String? oneTimeUrl;
  String? oneTimeNumber;
  String? loginSession;
  String? loginChannel;
  String? loginBotUrl;
  String? loginHint;
  bool needsEmailLink = false;
  SubscriptionProfile? profile;
  List<SavedSubscription> subscriptions = const [];
  Uri? providerWebPage;
  TunnelNode? connectedNode;
  String _savedLocationId = ServerLocation.auto.id;

  Timer? _sessionTimer;
  Timer? _loginPoll;
  Timer? _connectHangTimer;
  bool _connectHangLogged = false;
  TunnelNode? _hangWatchNode;
  DateTime? _loginStartedAt;
  DateTime? _connectedAt;
  DateTime? _connectStartedAt;
  int _diagAttempt = 0;
  bool _lastStartWasProbeFail = false;
  /// Country that last passed SoftProbe in Автовыбор (persisted).
  String? _lastGoodAutoCountryId;
  bool _lastGoodAutoCountryLoaded = false;
  /// Last SoftProbe egress (IP/country) for Auto subtitle / diagnostics.
  EgressProbeResult? lastEgress;

  /// Last SoftProbe-OK Reality endpoint (measured sticky; not speculative fronts-first).
  ({String countryId, String host, int port})? _lastGoodEndpoint;
  bool _lastGoodEndpointLoaded = false;
  StreamSubscription<String>? _vpnStatusSub;
  StreamSubscription<TunnelSpeed>? _trafficSub;
  int uploadBytesPerSec = 0;
  int downloadBytesPerSec = 0;
  int uploadBytesTotal = 0;
  int downloadBytesTotal = 0;
  int _reconnectBudget = 0;
  bool _wantConnected = false;
  /// Set by [disconnect]; cleared on user-initiated [connect]. Blocks
  /// [NetworkAutoConnect] from immediately undoing an intentional stop.
  bool _userStopped = false;
  bool _reconnectInFlight = false;
  /// Bumped to invalidate an in-flight [connect] / failover when user cancels.
  int _connectEpoch = 0;
  UiFlash? _uiFlash;
  String? _dismissedHomeNoticeId;

  AppStrings get strings => AppStrings(appSettings.language);

  /// Soft prompt after server-side Reality SNI rotation (K-Pax only).
  bool get showRefreshSubscriptionNotice =>
      isKPaxSubscription &&
      hasAccess &&
      !isLoginWaiting &&
      _dismissedHomeNoticeId != SettingsRepository.homeRefreshNoticeId;

  bool get isBusy =>
      connectionState == VpnConnectionState.connecting ||
      connectionState == VpnConnectionState.disconnecting;

  bool get isConnected => connectionState == VpnConnectionState.connected;

  /// Network/Wi‑Fi auto-connect may run only when the user has not stopped.
  bool get allowsNetworkAutoConnect => !_userStopped;

  bool get hasAccess =>
      linkState == SubscriptionLinkState.ready && account.hasAccess;

  bool get needsLink =>
      subscriptionUrl == null &&
      (linkState == SubscriptionLinkState.missing ||
          linkState == SubscriptionLinkState.failed);

  bool get subscriptionLoadFailed =>
      subscriptionUrl != null && linkState == SubscriptionLinkState.failed;

  /// Owned-brand access has really ended. A fetch that is still running or
  /// failed on the network is not an expiry, whatever the stored date says.
  bool get accessExpired =>
      isKPaxSubscription &&
      (linkState == SubscriptionLinkState.expired ||
          (linkState == SubscriptionLinkState.ready && !account.hasAccess));

  bool get isLoginWaiting =>
      loginSession != null && linkState == SubscriptionLinkState.loading;

  /// Payment, referrals and the account number exist only for owned-brand links.
  bool get isKPaxSubscription {
    final url = subscriptionUrl;
    return url != null && brandSubscriptionUri(url) != null;
  }

  /// Other providers may give a link without an end date.
  bool get hasExpiry => profile?.expiresAt != null;

  String get subscriptionName {
    final url = subscriptionUrl;
    if (url == null) return '';
    return subscriptionLabel(
      subscriptions.firstWhere(
        (item) => item.url == url,
        orElse: () => SavedSubscription(url: url),
      ),
    );
  }

  String subscriptionLabel(SavedSubscription item) {
    if (brandSubscriptionUri(item.url) != null) return AppBrand.current.appName;
    if (item.name.isNotEmpty) return item.name;
    if (looksLikeShare(item.url)) return strings.ownServer;
    final host = Uri.tryParse(item.url)?.host ?? '';
    return host.isEmpty ? strings.subscription : host;
  }

  List<ServerLocation> get locations {
    final seen = <String>{};
    final list = <ServerLocation>[ServerLocation.auto];
    // Any line defines a country: other providers may offer only Hy2 or only CDN lines.
    for (final node in profile?.nodes ?? const <TunnelNode>[]) {
      if (!seen.add(node.countryId)) continue;
      list.add(
        ServerLocation(
          id: node.countryId,
          countryCode: node.countryCode,
          nameRu: node.countryName,
          latencyMs: AppBrand.current.isXplm
              ? (lastProbeResults?[node.countryName] ?? -1)
              : -1,
        ),
      );
    }
    return list;
  }

  bool get canUseProNetworkTools => hasAccess;

  ServerLocation get effectiveLocation {
    final activeId = connectedNode?.countryId;
    if (activeId != null) {
      return locations.firstWhere(
        (item) => item.id == activeId,
        orElse: () => selectedLocation,
      );
    }
    if (locationMode == LocationMode.auto || selectedLocation.isAuto) {
      return ServerLocation.auto;
    }
    return locations.firstWhere(
      (item) => item.id == selectedLocation.id,
      orElse: () => ServerLocation.auto,
    );
  }

  String get statusLine {
    final s = strings;
    switch (connectionState) {
      case VpnConnectionState.disconnected:
        return errorMessage ?? s.notConnected;
      case VpnConnectionState.connecting:
        return errorMessage == s.reconnectingStatus
            ? s.reconnectingStatus
            : s.connectingStatus;
      case VpnConnectionState.connected:
        final name =
            connectedNode?.countryName ?? effectiveLocation.nameRu;
        final cc = lastEgress?.countryCode;
        if (cc != null &&
            cc.isNotEmpty &&
            (locationMode == LocationMode.auto || selectedLocation.isAuto)) {
          return '${s.connectedTo(name)} · $cc';
        }
        return s.connectedTo(name);
      case VpnConnectionState.disconnecting:
        return s.disconnectingStatus;
      case VpnConnectionState.error:
        return errorMessage ?? s.connectionError;
    }
  }

  /// One-shot UI hint for Home (snackbar / open account). Call [takeUiFlash].
  UiFlash? takeUiFlash() {
    final flash = _uiFlash;
    _uiFlash = null;
    return flash;
  }

  void _emitFlash(String message, {bool openAccount = false}) {
    _uiFlash = UiFlash(message: message, openAccount: openAccount);
    notifyListeners();
  }

  String get sessionLabel {
    final h = sessionDuration.inHours.toString().padLeft(2, '0');
    final m = (sessionDuration.inMinutes % 60).toString().padLeft(2, '0');
    final s = (sessionDuration.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  /// Live rates only: ↓ download/s ↑ upload/s (zeros until traffic moves).
  String get trafficStatsLabel {
    String rate(int bytesPerSec) {
      if (bytesPerSec < 1024) return '$bytesPerSec Б/с';
      if (bytesPerSec < 1024 * 1024) {
        return '${(bytesPerSec / 1024).toStringAsFixed(0)} КБ/с';
      }
      return '${(bytesPerSec / (1024 * 1024)).toStringAsFixed(1)} МБ/с';
    }

    return '↓ ${rate(downloadBytesPerSec)}   ↑ ${rate(uploadBytesPerSec)}';
  }

  String planLabel(SubscriptionPlan plan) {
    final s = strings;
    return switch (plan) {
      SubscriptionPlan.expired => s.planExpired,
      _ => subscriptionName.isEmpty ? s.planName : subscriptionName,
    };
  }

  Future<void> hydrate() async {
    appSettings = await _repository.loadAppSettings();
    proSettings = await _repository.loadProSettings();
    account = await _repository.loadAccount() ?? UserAccount.empty();
    _dismissedHomeNoticeId = await _repository.loadDismissedHomeNoticeId();
    final session = await _repository.loadSessionPrefs();
    userMode = session.mode;
    locationMode = session.locationMode;
    _lastGoodAutoCountryId = await _repository.loadLastGoodAutoCountry();
    _lastGoodAutoCountryLoaded = true;
    _lastGoodEndpoint = await _repository.loadLastGoodEndpoint();
    _lastGoodEndpointLoaded = true;

    _savedLocationId = session.locationId;
    if (!appSettings.rememberLastCountry) {
      selectedLocation = ServerLocation.auto;
      locationMode = LocationMode.auto;
    }

    subscriptions = await _repository.loadSubscriptions();
    subscriptionUrl = await _repository.loadSubscriptionUrl();
    if (subscriptionUrl == null && subscriptions.isNotEmpty) {
      subscriptionUrl = subscriptions.first.url;
    }
    if (subscriptionUrl == null) {
      linkState = SubscriptionLinkState.missing;
    } else {
      // Primary + reserve timeouts add up to minutes when the sub host is
      // throttled without VPN: show the UI and finish the fetch behind it.
      final load = reloadSubscription();
      final settled = await load
          .then((_) => true)
          .timeout(_hydrateSubscriptionWait, onTimeout: () => false);
      if (!settled) {
        _startupSubscriptionLoad = load;
        // The reload epoch was taken synchronously when the fetch started.
        final epoch = _subscriptionReloadEpoch;
        final restoreUrl = subscriptionUrl;
        if (profile == null && restoreUrl != null) {
          await _applyCachedSubscription(restoreUrl, epoch);
        }
        unawaited(
          load
              .whenComplete(() => _startupSubscriptionLoad = null)
              .then((_) async {
                if (!_disposed) await maybeAutoConnect();
              })
              .catchError((_) {}),
        );
      }
    }

    _restoreSavedLocation();
    _listenVpnStatus();
    if (!kIsWeb && Platform.isWindows) {
      await WindowsFirewall.clear();
      final wfpActive = await WindowsWfpKillSwitch().isActive();
      if (wfpActive &&
          (!proSettings.windowsExperimentalWfp || !proSettings.killSwitch)) {
        proSettings = proSettings.copyWith(
          killSwitch: true,
          windowsExperimentalWfp: true,
        );
        await _repository.saveProSettings(proSettings);
      }
      if (appSettings.launchAtLogin) {
        await WindowsStartup.setEnabled(true);
      }
    }
    await _diagnostics.start(enabled: appSettings.diagnosticsEnabled);
    isHydrated = true;
    notifyListeners();
    await _resumePendingLogin();
  }

  Future<void> _resumePendingLogin() async {
    if (subscriptionUrl != null) {
      await _clearPendingLogin();
      return;
    }
    final pending = await _repository.loadPendingLogin();
    if (pending == null) return;
    final started = DateTime.fromMillisecondsSinceEpoch(pending.startedMs);
    if (DateTime.now().difference(started) > const Duration(minutes: 30)) {
      await _clearPendingLogin();
      return;
    }
    loginSession = pending.session;
    loginChannel = pending.channel.isEmpty ? null : pending.channel;
    loginBotUrl = (pending.botUrl ?? '').isEmpty ? null : pending.botUrl;
    loginHint = (pending.hint ?? '').isEmpty ? null : pending.hint;
    oneTimeNumber = (pending.publicId ?? '').isEmpty ? null : pending.publicId;
    _loginStartedAt = started;
    linkState = SubscriptionLinkState.loading;
    linkError = null;
    notifyListeners();
    _loginPoll?.cancel();
    _loginPoll = Timer.periodic(const Duration(seconds: 2), (_) {
      unawaited(_pollLoginOnce());
    });
    await _pollLoginOnce();
  }

  Future<void> _clearPendingLogin() =>
      _queueLoginWrite(_repository.clearPendingLogin);

  Future<void> _persistPendingLogin() {
    final session = loginSession;
    final started = _loginStartedAt;
    if (session == null || session.isEmpty || started == null) {
      return _clearPendingLogin();
    }
    final channel = loginChannel ?? '';
    final bot = loginBotUrl;
    final hint = loginHint;
    final number = oneTimeNumber;
    return _queueLoginWrite(
      () => _repository.savePendingLogin(
        session: session,
        channel: channel,
        botUrl: bot,
        hint: hint,
        publicId: number,
        startedMs: started.millisecondsSinceEpoch,
      ),
    );
  }

  void _listenVpnStatus() {
    _vpnStatusSub ??= _service.statusStream.listen((status) {
      unawaited(_onVpnStatus(status));
    });
    _trafficSub ??= _service.trafficStream.listen((speed) {
      // SoftProbe + first packets arrive while still "connecting"; do not drop.
      if (!isConnected &&
          connectionState != VpnConnectionState.connecting) {
        return;
      }
      uploadBytesPerSec = speed.upBytesPerSec < 0 ? 0 : speed.upBytesPerSec;
      downloadBytesPerSec =
          speed.downBytesPerSec < 0 ? 0 : speed.downBytesPerSec;
      // Prefer platform session totals; otherwise integrate rates (~1 Hz streams).
      if (speed.upBytesTotal > 0 || speed.downBytesTotal > 0) {
        if (speed.upBytesTotal >= uploadBytesTotal) {
          uploadBytesTotal = speed.upBytesTotal;
        }
        if (speed.downBytesTotal >= downloadBytesTotal) {
          downloadBytesTotal = speed.downBytesTotal;
        }
      } else if (uploadBytesPerSec > 0 || downloadBytesPerSec > 0) {
        uploadBytesTotal += uploadBytesPerSec;
        downloadBytesTotal += downloadBytesPerSec;
      }
      notifyListeners();
    });
  }

  Future<void> _onVpnStatus(String status) async {
    final normalized = status.trim().toLowerCase();
    // iOS sing_box emits disconnected / connectionLost / error (not Android "stopped").
    const dropped = {'stopped', 'disconnected', 'connectionlost', 'error'};
    if (!dropped.contains(normalized)) return;
    final shouldRetry = ReconnectGate.shouldAttempt(
      connectionState: connectionState,
      wantConnected: _wantConnected,
      reconnectBudget: _reconnectBudget,
      reconnectInFlight: _reconnectInFlight,
    );

    final lastNode = connectedNode;
    final dropMs = _connectedAt == null
        ? null
        : DateTime.now().difference(_connectedAt!).inMilliseconds;
    final dropUp = uploadBytesTotal;
    final dropDown = downloadBytesTotal;
    // Engine status "stopped" is also the idle state at app start and the echo of our own
    // disconnect / failover stop. Only a tunnel that was really up and still wanted is a drop.
    if (connectionState == VpnConnectionState.connected &&
        _connectedAt != null &&
        _wantConnected) {
      _diagnostics.logTunnelDrop(
        node: lastNode,
        connectedMs: dropMs,
        upTotal: dropUp,
        downTotal: dropDown,
        errorCode: normalized,
      );
    }
    _sessionTimer?.cancel();
    _sessionTimer = null;
    _connectedAt = null;
    sessionDuration = Duration.zero;
    uploadBytesPerSec = 0;
    downloadBytesPerSec = 0;
    uploadBytesTotal = 0;
    downloadBytesTotal = 0;

    // Kill switch only strengthens TUN routing while up (strict_route). There is
    // no fail-closed outbound block after a drop — never claim traffic is held.
    if (!shouldRetry) {
      // In-flight reconnect already owns the loop — do not clear its state.
      if (_reconnectInFlight) return;
      connectedNode = null;
      connectionState = VpnConnectionState.disconnected;
      errorMessage = _wantConnected ? strings.reconnectFailed : null;
      notifyListeners();
      return;
    }

    await _attemptReconnect(lastNode);
  }

  Future<void> _attemptReconnect(TunnelNode? lastNode) async {
    if (!_wantConnected || _reconnectBudget <= 0 || _reconnectInFlight) return;
    _reconnectInFlight = true;
    final epoch = _connectEpoch;
    try {
      while (ReconnectGate.mayContinueLoop(
        wantConnected: _wantConnected,
        reconnectBudget: _reconnectBudget,
        epoch: epoch,
        activeEpoch: _connectEpoch,
      )) {
        _reconnectBudget -= 1;
        connectionState = VpnConnectionState.connecting;
        errorMessage = strings.reconnectingStatus;
        _armConnectHangWatchdog(node: lastNode);
        notifyListeners();

        await Future<void>.delayed(const Duration(seconds: 2));
        if (!_wantConnected || epoch != _connectEpoch) {
          _cancelConnectHangWatchdog();
          if (epoch == _connectEpoch) {
            connectionState = VpnConnectionState.disconnected;
            errorMessage = null;
            connectedNode = null;
            notifyListeners();
          }
          return;
        }

        try {
          final seed = lastNode ?? await _selectNode();
          _armConnectHangWatchdog(node: seed);
          _diagnostics.logConnectStart(seed);
          final node = await _startWithFailover(seed);
          if (!_wantConnected || epoch != _connectEpoch) {
            try {
              await _service.disconnect();
            } catch (_) {}
            return;
          }
          await WindowsFirewall.clear();
          connectedNode = node;
          connectionState = VpnConnectionState.connected;
          errorMessage = null;
          uploadBytesPerSec = 0;
          downloadBytesPerSec = 0;
          uploadBytesTotal = 0;
          downloadBytesTotal = 0;
          _connectedAt = DateTime.now();
          _cancelConnectHangWatchdog();
          _diagnostics.logConnectOk(
            node,
            attempt: _diagAttempt <= 0 ? 1 : _diagAttempt,
          );
          sessionDuration = Duration.zero;
          _sessionTimer?.cancel();
          _sessionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
            if (_connectedAt == null) return;
            sessionDuration = DateTime.now().difference(_connectedAt!);
            notifyListeners();
          });
          return;
        } catch (error) {
          connectedNode = null;
          if (epoch != _connectEpoch) return;
          if (_wantConnected && _reconnectBudget > 0) {
            _cancelConnectHangWatchdog();
            connectionState = VpnConnectionState.disconnected;
            errorMessage = strings.reconnectingStatus;
            notifyListeners();
            continue;
          }
          _cancelConnectHangWatchdog();
          _diagnostics.logConnectFail(
            error: error,
            errorCode: 'reconnect',
            attempt: _diagAttempt <= 0 ? null : _diagAttempt,
          );
          connectionState = VpnConnectionState.error;
          errorMessage = strings.reconnectFailed;
          notifyListeners();
          return;
        }
      }
    } finally {
      _reconnectInFlight = false;
    }
  }

  /// One-shot: if still [VpnConnectionState.connecting] after
  /// [kConnectHangTimeout], emit `connect_hang`, abort native start, and surface
  /// an error so the UI cannot sit on Connecting forever.
  void _armConnectHangWatchdog({TunnelNode? node}) {
    if (node != null) _hangWatchNode = node;
    _connectHangTimer?.cancel();
    _connectHangLogged = false;
    final epoch = _connectEpoch;
    _connectHangTimer = Timer(kConnectHangTimeout, () {
      if (_disposed) return;
      if (epoch != _connectEpoch) return;
      if (connectionState != VpnConnectionState.connecting) return;
      if (_connectHangLogged) return;
      _connectHangLogged = true;
      _diagnostics.logConnectHang(
        node: connectedNode ?? _hangWatchNode,
        attempt: _diagAttempt <= 0 ? null : _diagAttempt,
      );
      unawaited(_failHungConnect());
    });
  }

  Future<void> _failHungConnect() async {
    _wantConnected = false;
    _reconnectBudget = 0;
    _reconnectInFlight = false;
    _connectEpoch++;
    connectionState = VpnConnectionState.disconnecting;
    notifyListeners();
    try {
      await _service.disconnect().timeout(const Duration(seconds: 5));
      await WindowsFirewall.clear();
    } catch (_) {
      try {
        await _service.disconnect().timeout(const Duration(seconds: 2));
      } catch (_) {}
    } finally {
      if (!_disposed) {
        _sessionTimer?.cancel();
        _sessionTimer = null;
        _connectedAt = null;
        _hangWatchNode = null;
        sessionDuration = Duration.zero;
        uploadBytesPerSec = 0;
        downloadBytesPerSec = 0;
        connectedNode = null;
        connectionState = VpnConnectionState.error;
        errorMessage = strings.connectFailed;
        _cancelConnectHangWatchdog();
        notifyListeners();
      }
    }
  }

  void _cancelConnectHangWatchdog() {
    _connectHangTimer?.cancel();
    _connectHangTimer = null;
    _connectHangLogged = false;
  }

  void _restoreSavedLocation() {
    selectedLocation = locations.firstWhere(
      (item) => item.id == _savedLocationId,
      orElse: () => ServerLocation.auto,
    );
    if (selectedLocation.isAuto) locationMode = LocationMode.auto;
    _scrubMissingCountrySticky();
  }

  /// Drop sticky Auto/endpoint/country when that exit vanished from the sub
  /// (e.g. BG `enabled: false`) so one-tap does not re-pin a dead node.
  void _scrubMissingCountrySticky() {
    final ids = <String>{
      for (final node in profile?.nodes ?? const <TunnelNode>[])
        node.countryId.toLowerCase(),
    };
    final good = _lastGoodAutoCountryId?.toLowerCase();
    if (good != null && good.isNotEmpty && !ids.contains(good)) {
      _lastGoodAutoCountryId = null;
      unawaited(_repository.saveLastGoodAutoCountry(null));
    }
    final ep = _lastGoodEndpoint;
    if (ep != null && !ids.contains(ep.countryId.toLowerCase())) {
      _lastGoodEndpoint = null;
      unawaited(
        _repository.saveLastGoodEndpoint(countryId: '', host: '', port: 0),
      );
    }
    if (!_isAutoMode) {
      final id = selectedLocation.id.toLowerCase();
      if (id.isNotEmpty && id != 'auto' && !ids.contains(id)) {
        locationMode = LocationMode.auto;
        selectedLocation = ServerLocation.auto;
        _savedLocationId = ServerLocation.auto.id;
        unawaited(_persistSession());
      }
    }
  }

  Future<void> forgetSubscriptionLink() async {
    cancelLogin();
    final epoch = ++_accountEpoch;
    final clearedLogin = _pendingLoginWrites;
    if (isConnected) await disconnect();
    final settingsService = _service;
    if (settingsService is VpnSettingsService) {
      await (settingsService as VpnSettingsService).clearSavedAccess();
    }
    if (_disposed || epoch != _accountEpoch) return;
    final url = subscriptionUrl;
    final previousProfile = profile;
    final previousAccount = account;
    final previousProvider = providerWebPage;
    final previousSubscriptions = subscriptions;
    final previousState = linkState;
    if (url != null) {
      subscriptions = subscriptions.where((item) => item.url != url).toList();
    }
    subscriptionUrl = null;
    profile = null;
    providerWebPage = null;
    connectedNode = null;
    account = UserAccount.empty();
    selectedLocation = ServerLocation.auto;
    locationMode = LocationMode.auto;
    linkError = null;
    lastProbeResults = null;
    oneTimeUrl = null;
    oneTimeNumber = null;
    needsEmailLink = false;
    devices = const [];
    devicesError = null;
    isLoadingDevices = false;
    _devicesEpoch++;
    linkState = SubscriptionLinkState.missing;
    notifyListeners();
    try {
      await _persistAccountState();
      await clearedLogin;
      await _repository.clearSubscriptionCache().catchError((_) {});
    } catch (_) {
      if (!_disposed && epoch == _accountEpoch) {
        subscriptionUrl = url;
        profile = previousProfile;
        account = previousAccount;
        providerWebPage = previousProvider;
        subscriptions = previousSubscriptions;
        linkState = previousState;
        notifyListeners();
      }
      rethrow;
    }
  }

  /// Saves the link if it is new and makes it the active one.
  Future<void> _activate(String url) async {
    final epoch = ++_accountEpoch;
    if (connectionState != VpnConnectionState.disconnected) await disconnect();
    if (_disposed || epoch != _accountEpoch) return;
    if (subscriptions.every((item) => item.url != url)) {
      subscriptions = [...subscriptions, SavedSubscription(url: url)];
    }
    if (subscriptionUrl != url) {
      profile = null;
      account = UserAccount.empty();
      providerWebPage = null;
      connectedNode = null;
      lastProbeResults = null;
      devices = const [];
      devicesError = null;
      isLoadingDevices = false;
      _devicesEpoch++;
    }
    subscriptionUrl = url;
    linkState = SubscriptionLinkState.loading;
    notifyListeners();
    await _persistAccountState();
    if (_disposed || epoch != _accountEpoch) return;
    await reloadSubscription();
    if (_disposed || epoch != _accountEpoch) return;
    await _persistAccountState();
    // Login / import can finish after the post-frame launch hook missed hasAccess.
    unawaited(
      maybeAutoRefreshSubscription(trigger: SoftAutoRefreshTrigger.resume),
    );
  }

  Future<void> switchSubscription(String url) async {
    if (url == subscriptionUrl || isBusy) return;
    cancelLogin();
    await _activate(url);
  }

  Future<void> removeSubscription(String url) async {
    if (url == subscriptionUrl) {
      await forgetSubscriptionLink();
      if (subscriptions.isNotEmpty) await _activate(subscriptions.first.url);
      return;
    }
    subscriptions = subscriptions.where((item) => item.url != url).toList();
    await _persistAccountState();
    notifyListeners();
  }

  Future<void> _rename(String url, String name) async {
    final index = subscriptions.indexWhere((item) => item.url == url);
    if (index < 0 || subscriptions[index].name == name) return;
    subscriptions = [...subscriptions]
      ..[index] = subscriptions[index].named(name);
    await _persistAccountState();
  }

  void clearOneTimeLink() {
    oneTimeUrl = null;
    oneTimeNumber = null;
    notifyListeners();
  }

  void cancelLogin() {
    _loginEpoch++;
    _loginPoll?.cancel();
    _loginPoll = null;
    _loginStartedAt = null;
    loginSession = null;
    loginChannel = null;
    loginBotUrl = null;
    loginHint = null;
    unawaited(_clearPendingLogin().catchError((_) {}));
    if (linkState == SubscriptionLinkState.loading) {
      linkState = subscriptionUrl == null
          ? SubscriptionLinkState.missing
          : profile == null
          ? SubscriptionLinkState.failed
          : profile!.isExpired
          ? SubscriptionLinkState.expired
          : SubscriptionLinkState.ready;
    }
    notifyListeners();
  }

  Future<void> submitSubscriptionLink(String raw) async {
    oneTimeUrl = null;
    oneTimeNumber = null;
    cancelLogin();
    final text = normalizeContactInput(raw);
    final kpax = kPaxSubscriptionUri(text);
    if (kpax != null) {
      await _activate(kpax.toString());
      return;
    }
    // Other providers / raw share links — same as before login rewrite.
    final remote = subscriptionAddress(text);
    if (looksLikeShare(text) || remote != null) {
      await _activate(looksLikeShare(text) ? text : remote.toString());
      return;
    }
    await _beginContactLogin(text);
  }

  SubscriptionLinkState get _loginFailureState =>
      subscriptionUrl != null && profile != null
      ? (profile!.isExpired
            ? SubscriptionLinkState.expired
            : SubscriptionLinkState.ready)
      : SubscriptionLinkState.failed;

  Future<void> _beginContactLogin(String contact) async {
    final epoch = _loginEpoch;
    linkState = SubscriptionLinkState.loading;
    linkError = null;
    loginHint = null;
    loginBotUrl = null;
    loginChannel = null;
    loginSession = null;
    notifyListeners();
    if (!AppBrand.current.allowsTelegram && !_looksLikeEmail(contact)) {
      linkError = strings.emailOnlyContact;
      linkState = _loginFailureState;
      notifyListeners();
      return;
    }
    try {
      final result = await _subscriptions.loginWithContact(contact);
      if (_disposed || epoch != _loginEpoch) return;
      if (result.error != null || result.session.isEmpty) {
        linkError = result.error ?? strings.linkOpenFailed;
        linkState = _loginFailureState;
        notifyListeners();
        return;
      }
      loginSession = result.session;
      loginChannel = result.channel;
      loginBotUrl = (result.botUrl ?? '').isEmpty ? null : result.botUrl;
      loginHint = result.hint;
      oneTimeNumber = result.publicId;
      if (result.needsEmailLink) needsEmailLink = true;
      _loginStartedAt = DateTime.now();
      await _persistPendingLogin();
      if (_disposed || epoch != _loginEpoch) return;
      notifyListeners();
      _loginPoll?.cancel();
      _loginPoll = Timer.periodic(const Duration(seconds: 2), (_) {
        unawaited(_pollLoginOnce());
      });
      await _pollLoginOnce();
    } catch (_) {
      if (_disposed || epoch != _loginEpoch) return;
      linkError = strings.linkOpenFailed;
      linkState = _loginFailureState;
      notifyListeners();
    }
  }

  Future<void> submitLoginCode(String code) async {
    final session = loginSession;
    if (session == null || session.isEmpty) return;
    final epoch = _loginEpoch;
    linkError = null;
    notifyListeners();
    try {
      final status = await _subscriptions.confirmLoginCode(session, code);
      if (_disposed || epoch != _loginEpoch || loginSession != session) return;
      if (!status.isReady || status.url == null) {
        linkError = status.error ?? strings.badLoginCode;
        notifyListeners();
        return;
      }
      _loginPoll?.cancel();
      _loginPoll = null;
      loginSession = null;
      loginBotUrl = null;
      loginHint = null;
      loginChannel = null;
      if (status.needsEmailLink) needsEmailLink = true;
      await _clearPendingLogin();
      if (_disposed || epoch != _loginEpoch) return;
      oneTimeUrl = status.url.toString();
      oneTimeNumber = status.publicId ?? oneTimeNumber;
      await _activate(oneTimeUrl!);
      if (status.publicId != null) {
        await _rememberAccountNumber(status.publicId);
      }
    } catch (_) {
      if (_disposed || epoch != _loginEpoch) return;
      linkError = strings.linkOpenFailed;
      notifyListeners();
    }
  }

  Future<String?> startLinkEmail(String email) async {
    final token = subscriptionToken;
    if (token == null) return strings.openProfileForAccess;
    try {
      return await _subscriptions.startLinkEmail(token, email);
    } catch (_) {
      return strings.linkOpenFailed;
    }
  }

  Future<String?> confirmLinkEmail(String code) async {
    final token = subscriptionToken;
    if (token == null) return strings.openProfileForAccess;
    try {
      final error = await _subscriptions.confirmLinkEmail(token, code);
      if (error != null) return error;
      needsEmailLink = false;
      notifyListeners();
      return null;
    } catch (_) {
      return strings.linkOpenFailed;
    }
  }

  Future<void> _pollLoginOnce() async {
    final session = loginSession;
    if (session == null || session.isEmpty) return;
    final epoch = _loginEpoch;
    final requestKey = (epoch, session);
    if (_pollingLogin == requestKey) return;
    final started = _loginStartedAt;
    if (started != null &&
        DateTime.now().difference(started) > const Duration(minutes: 30)) {
      _loginPoll?.cancel();
      _loginPoll = null;
      loginSession = null;
      loginBotUrl = null;
      loginHint = null;
      await _clearPendingLogin();
      if (_disposed || epoch != _loginEpoch) return;
      linkError = strings.loginTimedOut;
      linkState = _loginFailureState;
      notifyListeners();
      return;
    }
    _pollingLogin = requestKey;
    try {
      final status = await _subscriptions.pollLoginStatus(session);
      if (_disposed || epoch != _loginEpoch || loginSession != session) return;
        if (status.isReady) {
        _loginPoll?.cancel();
        _loginPoll = null;
        loginSession = null;
        loginBotUrl = null;
        loginHint = null;
        loginChannel = null;
        if (status.needsEmailLink) needsEmailLink = true;
        await _clearPendingLogin();
        if (_disposed || epoch != _loginEpoch) return;
        oneTimeUrl = status.url.toString();
        oneTimeNumber = status.publicId ?? oneTimeNumber;
        await _activate(oneTimeUrl!);
        if (status.publicId != null) {
          await _rememberAccountNumber(status.publicId);
        }
        return;
      }
      if (status.isExpired) {
        _loginPoll?.cancel();
        _loginPoll = null;
        loginSession = null;
        loginBotUrl = null;
        loginHint = null;
        await _clearPendingLogin();
        if (_disposed || epoch != _loginEpoch) return;
        linkError = strings.loginTimedOut;
        linkState = _loginFailureState;
        notifyListeners();
      }
    } catch (_) {
      // Keep waiting: transient network blips should not abort login.
    } finally {
      if (_pollingLogin == requestKey) _pollingLogin = null;
    }
  }

  int _subscriptionReloadEpoch = 0;

  Future<void> reloadSubscription() async {
    final reloadEpoch = ++_subscriptionReloadEpoch;
    final url = subscriptionUrl;
    if (url == null) {
      linkState = SubscriptionLinkState.missing;
      profile = null;
      notifyListeners();
      return;
    }
    if (profile == null) {
      linkState = SubscriptionLinkState.loading;
      linkError = null;
      notifyListeners();
    }
    final kept = profile;
    try {
      if (looksLikeShare(url)) {
        profile = parseSubscription(url, trustInsecureFlags: true);
      } else {
        final fetched = await _subscriptions.fetch(Uri.parse(url));
        if (_disposed ||
            reloadEpoch != _subscriptionReloadEpoch ||
            url != subscriptionUrl) {
          return;
        }
        // Owned HTTPS subscription bodies must not honor share insecure flags.
        profile = parseSubscription(
          fetched.body,
          userinfo: fetched.userinfo,
          trustInsecureFlags: brandSubscriptionUri(url) == null,
        );
        providerWebPage = fetched.webPage;
        if (fetched.title != null) await _rename(url, fetched.title!);
        if (_disposed ||
            reloadEpoch != _subscriptionReloadEpoch ||
            url != subscriptionUrl) {
          return;
        }
        await _rememberAccountNumber(fetched.publicId);
        if (_disposed ||
            reloadEpoch != _subscriptionReloadEpoch ||
            url != subscriptionUrl) {
          return;
        }
        needsEmailLink = fetched.needsEmailLink;
        if (brandSubscriptionUri(url) != null) {
          unawaited(_repository.saveSubscriptionCache(url, fetched));
        }
      }
      final before = account;
      _applyProfile();
      _restoreSavedLocation();
      // A cold start without network renders from the stored expiry: keep it
      // current, or a renewal looks like "access ended" until the next login.
      if (account.plan != before.plan ||
          account.accessExpiresAt != before.accessExpiresAt) {
        await _persistAccountState().catchError((_) {});
        if (_disposed ||
            reloadEpoch != _subscriptionReloadEpoch ||
            url != subscriptionUrl) {
          return;
        }
      }
      if (linkState == SubscriptionLinkState.ready) {
        _lastSuccessfulSubscriptionRefreshAt = DateTime.now();
      }
    } on FormatException {
      if (_disposed ||
          reloadEpoch != _subscriptionReloadEpoch ||
          url != subscriptionUrl) {
        return;
      }
      linkError = strings.emptySubscription;
      if (kept != null && account.hasAccess) {
        profile = kept;
        linkState = SubscriptionLinkState.ready;
      } else {
        profile = null;
        linkState = SubscriptionLinkState.failed;
      }
    } on SubscriptionRejected {
      if (_disposed ||
          reloadEpoch != _subscriptionReloadEpoch ||
          url != subscriptionUrl) {
        return;
      }
      profile = null;
      linkState = SubscriptionLinkState.expired;
      account = account.copyWith(
        plan: SubscriptionPlan.expired,
        accessExpiresAt: DateTime.now().subtract(const Duration(minutes: 1)),
      );
      unawaited(_repository.saveAccount(account));
      unawaited(_repository.clearSubscriptionCache().catchError((_) {}));
    } catch (_) {
      if (_disposed ||
          reloadEpoch != _subscriptionReloadEpoch ||
          url != subscriptionUrl) {
        return;
      }
      // Cold start with the sub host unreachable: run from the last good body
      // until the server-signed expiry date instead of showing a dead app.
      if (kept == null && await _applyCachedSubscription(url, reloadEpoch)) {
        notifyListeners();
        return;
      }
      if (_disposed ||
          reloadEpoch != _subscriptionReloadEpoch ||
          url != subscriptionUrl) {
        return;
      }
      // Fail closed for K-Pax when local access already ended or never loaded.
      final kpaxExpired = isKPaxSubscription && !account.hasAccess;
      if (kept == null || kpaxExpired) {
        profile = null;
        linkError = strings.linkOpenFailed;
        linkState = SubscriptionLinkState.failed;
      } else {
        // Offline grace: keep last good profile only while local expiry still valid.
        profile = kept;
        linkState = SubscriptionLinkState.ready;
      }
    }
    notifyListeners();
  }

  /// Applies the stored body of an owned subscription when the server cannot
  /// be reached. Fails closed: no cache for this URL, no expiry date, or a date
  /// in the past all mean "not applied". A server rejection clears the cache,
  /// so a revoked account is only served while the host stays unreachable.
  Future<bool> _applyCachedSubscription(String url, int reloadEpoch) async {
    if (brandSubscriptionUri(url) == null) return false;
    final FetchedSubscription? cached;
    try {
      cached = await _repository.loadSubscriptionCache(url);
    } catch (_) {
      return false;
    }
    if (cached == null ||
        _disposed ||
        reloadEpoch != _subscriptionReloadEpoch ||
        url != subscriptionUrl) {
      return false;
    }
    final SubscriptionProfile restored;
    try {
      restored = parseSubscription(
        cached.body,
        userinfo: cached.userinfo,
        trustInsecureFlags: false,
      );
    } catch (_) {
      return false;
    }
    if (restored.expiresAt == null || restored.isExpired) return false;
    profile = restored;
    needsEmailLink = cached.needsEmailLink;
    await _rememberAccountNumber(cached.publicId);
    if (_disposed ||
        reloadEpoch != _subscriptionReloadEpoch ||
        url != subscriptionUrl) {
      return false;
    }
    _applyProfile();
    _restoreSavedLocation();
    linkError = null;
    return linkState == SubscriptionLinkState.ready;
  }

  Future<void> _rememberAccountNumber(String? id) async {
    final number = id?.trim() ?? '';
    final prefix = RegExp.escape(AppBrand.current.accountPrefix);
    if (!isKPaxSubscription ||
        !RegExp('^$prefix-\\d{5,8}\$').hasMatch(number) ||
        account.userId == number) {
      return;
    }
    account = account.copyWith(userId: number);
    notifyListeners();
    await _persistAccountState();
  }

  void _applyProfile() {
    final current = profile;
    if (current == null) return;
    if (current.isExpired) {
      linkState = SubscriptionLinkState.expired;
      account = account.copyWith(
        plan: SubscriptionPlan.expired,
        accessExpiresAt: current.expiresAt,
        displayName: subscriptionName,
      );
      return;
    }
    linkState = SubscriptionLinkState.ready;
    // Owned brand must send expire via subscription-userinfo. Without it keep
    // any still-valid local expiry; only grant a one-shot grace when none exists.
    // Never roll a fresh +36h window on every successful refresh.
    final fromProfile = current.expiresAt;
    final DateTime expiry;
    if (fromProfile != null) {
      expiry = fromProfile;
    } else if (account.accessExpiresAt.isAfter(DateTime.now()) &&
        account.userId.isNotEmpty) {
      expiry = account.accessExpiresAt;
    } else if (isKPaxSubscription) {
      expiry = DateTime.now().add(const Duration(hours: 36));
    } else {
      expiry = DateTime.now().add(const Duration(days: 3650));
    }
    account = account.copyWith(
      plan: SubscriptionPlan.trial,
      accessExpiresAt: expiry,
      displayName: subscriptionName,
    );
  }

  Future<void> maybeAutoConnect() async {
    if (!appSettings.autoConnectOnLaunch) return;
    if (!hasAccess) return;
    if (isConnected || isBusy) return;
    // Launch auto-connect is an intentional start for this session.
    await connect(userInitiated: true);
  }

  /// Soft subscription refresh (same path as Account → Refresh).
  ///
  /// - [SoftAutoRefreshTrigger.launch]: once per cold start; arms a single
  ///   deferred retry when skipped (no access / failed load) or the fetch does
  ///   not record a fresh success (offline).
  /// - [SoftAutoRefreshTrigger.deferred]: one connectivity/timer retry after
  ///   launch armed it.
  /// - [SoftAutoRefreshTrigger.resume]: foreground resume; cooldown only.
  ///
  /// Always respects [_autoRefreshCooldown]. Failures stay soft —
  /// [reloadSubscription] keeps the last good profile.
  Future<void> maybeAutoRefreshSubscription({
    SoftAutoRefreshTrigger trigger = SoftAutoRefreshTrigger.launch,
  }) async {
    if (_disposed) return;
    if (subscriptionUrl == null || isLoginWaiting) return;
    // No access yet (hydrate race / not ready): launch arms one soft deferred retry.
    // Offline failed loads set subscriptionLoadFailed and continue below.
    if (!hasAccess && !subscriptionLoadFailed) {
      if (trigger == SoftAutoRefreshTrigger.launch) {
        _launchAutoRefreshAttempted = true;
        _armDeferredAutoRefresh();
      }
      return;
    }
    if (isRefreshingServers) return;

    if (trigger == SoftAutoRefreshTrigger.launch) {
      if (_launchAutoRefreshAttempted) return;
      _launchAutoRefreshAttempted = true;
    } else if (trigger == SoftAutoRefreshTrigger.deferred) {
      if (!_deferredAutoRefreshArmed || _deferredAutoRefreshUsed) return;
      _deferredAutoRefreshUsed = true;
      _deferredAutoRefreshArmed = false;
      _cancelDeferredAutoRefreshTimer();
    }

    final last = _lastSuccessfulSubscriptionRefreshAt;
    if (last != null &&
        DateTime.now().difference(last) < _autoRefreshCooldown) {
      if (showRefreshSubscriptionNotice) {
        await dismissRefreshSubscriptionNotice();
      }
      return;
    }

    final successBefore = _lastSuccessfulSubscriptionRefreshAt;
    await refreshServers();
    if (_disposed) return;

    final gotFreshSuccess =
        _lastSuccessfulSubscriptionRefreshAt != null &&
        _lastSuccessfulSubscriptionRefreshAt != successBefore;
    if (trigger == SoftAutoRefreshTrigger.launch && !gotFreshSuccess) {
      _armDeferredAutoRefresh();
    }

    if (linkState == SubscriptionLinkState.ready &&
        showRefreshSubscriptionNotice) {
      await dismissRefreshSubscriptionNotice();
    }
  }

  void _armDeferredAutoRefresh() {
    if (_disposed || _deferredAutoRefreshUsed || _deferredAutoRefreshArmed) {
      return;
    }
    _deferredAutoRefreshArmed = true;
    _deferredAutoRefreshTimer?.cancel();
    _deferredAutoRefreshTimer = Timer(_deferredAutoRefreshDelay, () {
      unawaited(
        maybeAutoRefreshSubscription(trigger: SoftAutoRefreshTrigger.deferred),
      );
    });
  }

  void _cancelDeferredAutoRefreshTimer() {
    _deferredAutoRefreshTimer?.cancel();
    _deferredAutoRefreshTimer = null;
  }

  /// Connectivity restored — deferred sub refresh + serialized reconnect (B3).
  Future<void> onConnectivityRestored() async {
    if (_disposed) return;
    if (_deferredAutoRefreshArmed && !_deferredAutoRefreshUsed) {
      await maybeAutoRefreshSubscription(
        trigger: SoftAutoRefreshTrigger.deferred,
      );
    }
    // Wi‑Fi↔cell / resume path: only reconnect when we still want the tunnel
    // and ReconnectGate allows (fail-closed — no silent clearnet Connected).
    if (ReconnectGate.shouldAttempt(
      connectionState: connectionState,
      wantConnected: _wantConnected,
      reconnectBudget: _reconnectBudget,
      reconnectInFlight: _reconnectInFlight,
    )) {
      // Drop is observed as connected→...; arm a soft reconnect attempt.
      unawaited(_attemptReconnectFromNetworkChange());
    }
  }

  Future<void> _attemptReconnectFromNetworkChange() async {
    if (_disposed || _reconnectInFlight) return;
    if (!_wantConnected || connectionState != VpnConnectionState.connected) {
      return;
    }
    // Soft re-verify after roam/resume; SoftProbe fail leaves Connected only
    // until the engine status drop triggers the existing reconnect gate.
    final service = _service;
    if (service is! TunnelConnectivityVerifier) return;
    final verifier = service as TunnelConnectivityVerifier;
    try {
      await verifier.verifyConnectivity();
    } catch (_) {
      // SoftProbe failed after roam — existing drop/reconnect handlers apply.
    }
  }

  Future<void> _appSettingsWrites = Future<void>.value();

  Future<void> updateAppSettings(AppSettings settings) {
    final next = _appSettingsWrites
        .catchError((_) {})
        .then((_) => _updateAppSettings(settings));
    _appSettingsWrites = next;
    return next;
  }

  Future<void> _updateAppSettings(AppSettings settings) async {
    final previous = appSettings;
    final launchChanged = settings.launchAtLogin != previous.launchAtLogin;
    appSettings = settings;
    _diagnostics.setEnabled(settings.diagnosticsEnabled);
    notifyListeners();
    try {
      if (launchChanged) {
        await WindowsStartup.setEnabled(settings.launchAtLogin);
      }
      final settingsService = _service;
      if (settingsService is VpnSettingsService) {
        await (settingsService as VpnSettingsService).applyAppSettings(
          settings,
        );
      }
      await _repository.saveAppSettings(settings);
    } catch (_) {
      final settingsService = _service;
      if (settingsService is VpnSettingsService) {
        try {
          await (settingsService as VpnSettingsService).applyAppSettings(
            previous,
          );
        } catch (_) {
          // Keep the original error; the UI restores the previous selection.
        }
      }
      if (identical(appSettings, settings)) {
        appSettings = previous;
      } else if (launchChanged) {
        appSettings = appSettings.copyWith(
          launchAtLogin: previous.launchAtLogin,
        );
      }
      if (!_disposed) notifyListeners();
      rethrow;
    }
  }

  Future<void> setUserMode(AppUserMode mode) async {
    if (userMode == mode) return;
    userMode = mode;
    notifyListeners();
    await _persistSession();
  }

  Future<void> setLocationMode(LocationMode mode) async {
    if (locationMode == mode) return;
    locationMode = mode;
    if (mode == LocationMode.auto) {
      selectedLocation = ServerLocation.auto;
    }
    notifyListeners();
    await _persistSession();
    await _reconnectAfterLocationChange();
  }

  Future<void> selectLocation(ServerLocation location) async {
    final same =
        selectedLocation.id == location.id &&
        locationMode ==
            (location.isAuto ? LocationMode.auto : LocationMode.country);
    selectedLocation = location;
    locationMode = location.isAuto ? LocationMode.auto : LocationMode.country;
    notifyListeners();
    await _persistSession();
    if (same) return;
    await _reconnectAfterLocationChange();
  }

  /// When already connected/connecting, apply the new country/Auto by restarting
  /// the tunnel. Disconnected picks only update preference (manual Connect).
  Future<void> _reconnectAfterLocationChange() async {
    if (_disposed) return;
    final active = isConnected ||
        connectionState == VpnConnectionState.connecting ||
        _reconnectInFlight;
    if (!active) return;

    _userStopped = false;
    _wantConnected = true;
    // Invalidate in-flight connect / drop-reconnect so they cannot win the race.
    final epoch = ++_connectEpoch;
    _reconnectBudget = 0;
    _cancelConnectHangWatchdog();
    _sessionTimer?.cancel();
    _sessionTimer = null;
    _connectedAt = null;
    connectedNode = null;
    uploadBytesPerSec = 0;
    downloadBytesPerSec = 0;
    uploadBytesTotal = 0;
    downloadBytesTotal = 0;
    sessionDuration = Duration.zero;
    connectionState = VpnConnectionState.connecting;
    errorMessage = strings.reconnectingStatus;
    notifyListeners();

    try {
      await _service.disconnect().timeout(const Duration(seconds: 8));
    } catch (_) {}

    var spins = 0;
    while (_reconnectInFlight && spins < 40) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      spins++;
    }

    if (_disposed || epoch != _connectEpoch || !_wantConnected) return;

    if (connectionState == VpnConnectionState.connected) {
      try {
        await _service.disconnect().timeout(const Duration(seconds: 4));
      } catch (_) {}
    }
    connectedNode = null;
    connectionState = VpnConnectionState.disconnected;
    errorMessage = null;
    notifyListeners();
    await connect(userInitiated: true);
  }

  Future<void> updateProSettings(ProSettings settings) async {
    final previous = proSettings;
    // Unsupported platforms must never persist or apply kill switch (P0.6).
    // Windows WFP only when experimental flag is on (default OFF).
    var normalized = settings;
    if (KillSwitchCapabilities.forceDisabled(
      windowsExperimentalWfp: settings.windowsExperimentalWfp,
    )) {
      normalized = settings.copyWith(killSwitch: false);
    }
    final lifted = proSettings.killSwitch && !normalized.killSwitch;
    final wfpLifted = proSettings.windowsExperimentalWfp &&
        !normalized.windowsExperimentalWfp;
    proSettings = normalized;
    notifyListeners();
    try {
      await _repository.saveProSettings(normalized);
    } catch (_) {
      if (identical(proSettings, normalized)) proSettings = previous;
      if (!_disposed) notifyListeners();
      rethrow;
    }
    if (lifted || wfpLifted) {
      await WindowsFirewall.clear();
      await WindowsWfpKillSwitch().clear();
    }
  }

  Future<void> refreshServers() async {
    if (isRefreshingServers) return;
    isRefreshingServers = true;
    notifyListeners();
    await reloadSubscription();
    isRefreshingServers = false;
    notifyListeners();
  }

  Future<void> dismissRefreshSubscriptionNotice() async {
    _dismissedHomeNoticeId = SettingsRepository.homeRefreshNoticeId;
    notifyListeners();
    await _repository.dismissHomeNotice(SettingsRepository.homeRefreshNoticeId);
  }

  Future<void> refreshSubscriptionFromNotice() async {
    await refreshServers();
    if (linkState == SubscriptionLinkState.ready) {
      await dismissRefreshSubscriptionNotice();
      _emitFlash(strings.serversUpdated);
    }
  }

  /// After email/Telegram confirm page opens the app via `kpax://confirmed`.
  Future<void> onLoginConfirmedDeepLink() async {
    if (loginSession != null) {
      await _pollLoginOnce();
      if (hasAccess) {
        _emitFlash(strings.loginConfirmedFlash, openAccount: true);
      } else if (linkError != null) {
        _emitFlash(linkError!, openAccount: true);
      }
      return;
    }
    await refreshAccessAfterPayment(openAccount: true);
  }

  /// After `/pay/done` — reload the same subscription without re-login.
  Future<void> refreshAccessAfterPayment({bool openAccount = false}) async {
    if (subscriptionUrl == null) {
      linkError = strings.openProfileForAccess;
      notifyListeners();
      _emitFlash(strings.openProfileForAccess, openAccount: true);
      return;
    }
    await refreshServers();
    if (hasAccess) {
      _emitFlash(strings.paidRefreshDone, openAccount: openAccount);
    } else if (linkError != null) {
      _emitFlash(linkError!, openAccount: openAccount);
    } else {
      _emitFlash(strings.paidRefreshDone, openAccount: openAccount);
    }
  }

  String? get subscriptionToken {
    final url = subscriptionUrl;
    if (url == null) return null;
    final uri = kPaxSubscriptionUri(url);
    if (uri == null) return null;
    final path = uri.path;
    if (!path.startsWith('/s/')) return null;
    final token = path.substring(3);
    return token.isEmpty ? null : token;
  }

  List<ConnectedDeviceInfo> devices = const [];
  bool isLoadingDevices = false;
  String? devicesError;

  final Set<(String, String)> _removingDeviceRequests = {};
  Set<String> get removingDeviceIds => _removingDeviceRequests
      .where((request) => request.$1 == subscriptionToken)
      .map((request) => request.$2)
      .toSet();

  Future<void> loadDevices() async {
    final token = subscriptionToken;
    final epoch = ++_devicesEpoch;
    if (token == null) {
      devices = const [];
      devicesError = null;
      isLoadingDevices = false;
      notifyListeners();
      return;
    }
    isLoadingDevices = true;
    devicesError = null;
    notifyListeners();
    try {
      final loaded = await _subscriptions.fetchDevices(token);
      if (_disposed || epoch != _devicesEpoch || token != subscriptionToken) {
        return;
      }
      devices = loaded;
    } catch (_) {
      if (_disposed || epoch != _devicesEpoch || token != subscriptionToken) {
        return;
      }
      devicesError = strings.devicesLoadFailed;
      devices = const [];
    } finally {
      if (!_disposed && epoch == _devicesEpoch && token == subscriptionToken) {
        isLoadingDevices = false;
        notifyListeners();
      }
    }
  }

  Future<bool> kickDevice(String deviceId) async {
    final token = subscriptionToken;
    if (token == null ||
        deviceId.isEmpty ||
        _removingDeviceRequests.contains((token, deviceId))) {
      return false;
    }
    _removingDeviceRequests.add((token, deviceId));
    notifyListeners();
    try {
      final ok = await _subscriptions.kickDevice(token, deviceId);
      if (_disposed || token != subscriptionToken) return false;
      if (ok) await loadDevices();
      return ok;
    } catch (_) {
      return false;
    } finally {
      _removingDeviceRequests.remove((token, deviceId));
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> toggleConnection() async {
    if (connectionState == VpnConnectionState.disconnecting) return;
    if (isConnected || connectionState == VpnConnectionState.connecting) {
      await disconnect();
      return;
    }
    await connect();
  }

  Future<void> _start(TunnelNode node) async {
    // Engine start alone is not enough — probe data-plane before claiming this
    // node. Failures throw so [_startWithFailover] can try spares. Probes use
    // short timeouts (see tunnel_connectivity.dart); attempt/deadline caps
    // prevent multi-minute loops.
    _lastStartWasProbeFail = false;
    await _service.connect(
      location: effectiveLocation,
      settings: proSettings,
      appSettings: appSettings,
      node: node,
    );
    // P1.2: never claim Connected without SoftProbe. Engines without a
    // verifier are treated as inconclusive (fail closed), not as success.
    if (_service is! TunnelConnectivityVerifier) {
      _lastStartWasProbeFail = true;
      try {
        await _service.disconnect();
      } catch (_) {}
      throw StateError(
        'VPN engine has no SoftProbe verifier — refusing Connected',
      );
    }
    final verifier = _service as TunnelConnectivityVerifier;
    EgressProbeResult? egress;
    try {
      egress = await verifier.verifyConnectivity();
    } catch (error) {
      _lastStartWasProbeFail = true;
      lastEgress = null;
      _diagnostics.logProbeFail(node, error, attempt: _diagAttempt);
      try {
        await _service.disconnect();
      } catch (_) {}
      rethrow;
    }
    // Keep only the current connection attempt's egress proof.
    lastEgress = egress;
    final score = SmartConnectScorer.score(
      egress: lastEgress,
      expectedCountryCode: node.countryId,
    );
    // Fail closed: no Connected without IP-bound SoftProbe (country alone ≠ proof).
    if (score <= -1000 ||
        lastEgress == null ||
        !lastEgress!.ok ||
        (lastEgress!.ip ?? '').trim().isEmpty) {
      _lastStartWasProbeFail = true;
      lastEgress = null;
      final error = StateError(
        'SoftProbe egress inconclusive — refusing Connected',
      );
      _diagnostics.logProbeFail(node, error, attempt: _diagAttempt);
      try {
        await _service.disconnect();
      } catch (_) {}
      throw error;
    }
    _diagnostics.logTrafficConfirmed(
      node,
      attempt: _diagAttempt,
      source: lastEgress!.source,
    );
    connectedNode = node;
  }

  List<TunnelKind> _kindOrder() {
    // Reality → gRPC → WS/CDN → plain TLS → SS → UDP.
    const tcp = [
      TunnelKind.reality,
      TunnelKind.grpc,
      TunnelKind.message,
      TunnelKind.tls,
      TunnelKind.shadowsocks,
    ];
    const udpFirst = [
      TunnelKind.hy2,
      TunnelKind.tuic,
      TunnelKind.reality,
      TunnelKind.grpc,
      TunnelKind.message,
      TunnelKind.tls,
      TunnelKind.shadowsocks,
    ];
    const standard = [
      TunnelKind.reality,
      TunnelKind.grpc,
      TunnelKind.message,
      TunnelKind.tls,
      TunnelKind.shadowsocks,
      TunnelKind.hy2,
      TunnelKind.tuic,
    ];
    final chain = switch (proSettings.bypassMode) {
      BypassMode.tcpOnly => tcp,
      BypassMode.udpPrefer => udpFirst,
      BypassMode.auto => standard,
    };
    final forced = switch (proSettings.protocol) {
      TunnelProtocol.auto => null,
      TunnelProtocol.vlessReality => TunnelKind.reality,
      TunnelProtocol.hysteria2 => TunnelKind.hy2,
      TunnelProtocol.grpc => TunnelKind.grpc,
      TunnelProtocol.tuic => TunnelKind.tuic,
      TunnelProtocol.message => TunnelKind.message,
      TunnelProtocol.wireguard => TunnelKind.wireguard,
      TunnelProtocol.amneziaWg => TunnelKind.amneziaWg,
    };
    if (forced == null) return chain;
    if (!proSettings.protocolFallback) return [forced];
    return [forced, ...chain.where((kind) => kind != forced)];
  }

  bool get _isAutoMode =>
      locationMode == LocationMode.auto || selectedLocation.isAuto;

  Future<void> _ensureLastGoodAutoCountryLoaded() async {
    if (_lastGoodAutoCountryLoaded) return;
    _lastGoodAutoCountryLoaded = true;
    try {
      _lastGoodAutoCountryId = await _repository.loadLastGoodAutoCountry();
    } catch (_) {
      _lastGoodAutoCountryId = null;
    }
  }

  Future<void> _rememberGoodAutoCountry(TunnelNode node) async {
    if (!_isAutoMode) return;
    final id = node.countryId.trim().toLowerCase();
    if (id.isEmpty) return;
    _lastGoodAutoCountryId = id;
    try {
      await _repository.saveLastGoodAutoCountry(id);
    } catch (_) {}
  }

  Future<void> _ensureLastGoodEndpointLoaded() async {
    if (_lastGoodEndpointLoaded) return;
    _lastGoodEndpointLoaded = true;
    try {
      _lastGoodEndpoint = await _repository.loadLastGoodEndpoint();
    } catch (_) {
      _lastGoodEndpoint = null;
    }
  }

  /// Persist the Reality path that SoftProbe actually accepted (any mode).
  /// Next connect prefers this host:port so filtered :443 does not re-fail every time.
  Future<void> _rememberGoodEndpoint(TunnelNode node) async {
    if (node.kind != TunnelKind.reality) return;
    final id = node.countryId.trim().toLowerCase();
    final host = node.host.trim();
    final port = node.port == 0 ? 443 : node.port;
    if (id.isEmpty || host.isEmpty || port <= 0) return;
    _lastGoodEndpoint = (countryId: id, host: host, port: port);
    try {
      await _repository.saveLastGoodEndpoint(
        countryId: id,
        host: host,
        port: port,
      );
    } catch (_) {}
  }

  Future<TunnelNode> _selectNode({
    Set<String>? excludeCountryIds,
    Set<String>? excludeEndpoints,
  }) async {
    if (_isAutoMode) {
      await _ensureLastGoodAutoCountryLoaded();
    }
    final nodes = profile?.nodes ?? const <TunnelNode>[];
    final countryId = _isAutoMode ? null : selectedLocation.id;
    final order = _kindOrder();
    final pool = nodes.where((node) {
      if (countryId != null && node.countryId != countryId) return false;
      if (excludeCountryIds != null &&
          excludeCountryIds.contains(node.countryId)) {
        return false;
      }
      if (excludeEndpoints != null &&
          excludeEndpoints.contains(_endpointKey(node))) {
        return false;
      }
      return order.contains(node.kind);
    }).toList();
    if (pool.isEmpty) {
      throw StateError('no node');
    }
    // Spread load across near-best countries only in Автовыбор (not manual country).
    return _autoServerAndType(pool, order, spreadLoad: countryId == null);
  }

  /// Start [first], then same-country spares. In Auto only, keep picking other
  /// countries until the pool is exhausted.
  Future<TunnelNode> _startWithFailover(TunnelNode first) async {
    final tried = <String>{};
    final triedCountries = <String>{first.countryId};
    Object? lastError;
    // Cap attempts/deadline so dead endpoints + HTTPS probes cannot burn minutes.
    // Fail-fast SoftProbe (~2.2s) makes each hop cheaper; keep enough hops for
    // :443 → RU front → next country without a 70s "Подключение…" hang.
    final ios = !kIsWeb && Platform.isIOS;
    final deadline = DateTime.now().add(
      Duration(seconds: ios ? 45 : 55),
    );
    var attempts = 0;
    final maxAttempts = ios ? 4 : 6;

    Future<TunnelNode?> tryStart(TunnelNode node, {bool disconnectFirst = false}) async {
      if (!_wantConnected) return null;
      if (attempts >= maxAttempts || DateTime.now().isAfter(deadline)) {
        return null;
      }
      attempts += 1;
      _diagAttempt = attempts;
      // Keep hang payload on the latest try; do not re-arm (once per attempt).
      _hangWatchNode = node;
      tried.add(_endpointKey(node));
      triedCountries.add(node.countryId);
      if (disconnectFirst || attempts > 1) {
        _diagnostics.logFailoverTry(node, attempt: attempts);
      }
      if (disconnectFirst) {
        try {
          await _service.disconnect();
        } catch (_) {}
      }
      if (!_wantConnected) return null;
      try {
        await _start(node);
        return node;
      } catch (e) {
        lastError = e;
        if (!_lastStartWasProbeFail) {
          _diagnostics.logConnectFail(
            node: node,
            error: e,
            errorCode: 'start',
            attempt: attempts,
          );
        }
        return null;
      }
    }

    Future<TunnelNode?> trySpares(TunnelNode from) async {
      if (!proSettings.protocolFallback) return null;
      var spare = _spareFor(from, tried);
      while (spare != null) {
        // Budget exhausted → tryStart returns null without marking [tried],
        // which would otherwise spin forever on the same spare.
        if (attempts >= maxAttempts || DateTime.now().isAfter(deadline)) {
          return null;
        }
        final ok = await tryStart(spare, disconnectFirst: true);
        if (ok != null) return ok;
        if (attempts >= maxAttempts || DateTime.now().isAfter(deadline)) {
          return null;
        }
        if (!tried.contains(_endpointKey(spare))) {
          tried.add(_endpointKey(spare));
        }
        spare = _spareFor(spare, tried);
      }
      return null;
    }

    final primary = await tryStart(first);
    if (primary != null) return primary;

    final spareOk = await trySpares(first);
    if (spareOk != null) return spareOk;

    if (!_isAutoMode) {
      throw lastError ?? StateError('connect failed');
    }

    // Auto: jump to another country after same-country path is exhausted.
    while (_wantConnected &&
        attempts < maxAttempts &&
        DateTime.now().isBefore(deadline)) {
      final TunnelNode next;
      try {
        next = await _selectNode(
          excludeCountryIds: triedCountries,
          excludeEndpoints: tried,
        );
      } catch (_) {
        throw lastError ?? StateError('connect failed');
      }
      final started = await tryStart(next, disconnectFirst: true);
      if (started != null) return started;
      final nextSpare = await trySpares(next);
      if (nextSpare != null) return nextSpare;
    }
    throw lastError ??
        StateError(
          ios
              ? '[FAILOVER_BUDGET] iOS: не удалось подключить за отведённое время'
              : 'connect cancelled',
        );
  }

  /// Reachable server among near-best RTTs. Message lines stay out of the race
  /// unless they are the only allowed profile.
  Future<TunnelNode> _autoServerAndType(
    List<TunnelNode> pool,
    List<TunnelKind> order, {
    bool spreadLoad = true,
  }) async {
    final messagesOnly = pool.every((node) => node.kind == TunnelKind.message);
    final race = messagesOnly
        ? pool
        : pool.where((node) => node.kind != TunnelKind.message).toList();
    final source = race.isEmpty ? pool : race;
    // Protocol order wins first; among Reality prefer :443, then RU fronts.
    for (final kind in order) {
      final same = _preferPrimaryEndpoints(
        source.where((node) => node.kind == kind).toList(),
      );
      if (same.isEmpty) continue;
      return _pickNearBest(same, spreadLoad: spreadLoad);
    }
    return _preferType(pool, order);
  }

  /// Reality sticky order:
  /// 1) Direct exit :443 (lowest latency when the path works)
  /// 2) RU front ports (panel `front_ports`, typically 2443–2445) — spare
  /// 3) Self-steal / other ports (:2053, …)
  ///
  /// 1.0.69 put fronts first; that blackholed some users (status-bar VPN,
  /// zero traffic). SoftProbe+Clash gate + failover still reach fronts when
  /// bare :443 is filtered. Panel subscription keeps fronts first for Hiddify.
  /// Measured sticky ([_lastGoodEndpoint]) may reuse a proven front without
  /// making fronts-first the default for every account.
  List<TunnelNode> _preferPrimaryEndpoints(List<TunnelNode> nodes) {
    if (nodes.length <= 1) return nodes;
    if (nodes.first.kind != TunnelKind.reality) return nodes;
    final direct443 = <TunnelNode>[];
    final fronts = <TunnelNode>[];
    final other = <TunnelNode>[];
    for (final node in nodes) {
      final port = node.port == 0 ? 443 : node.port;
      if (port == 443) {
        direct443.add(node);
      } else if (_isRuFrontPort(port)) {
        fronts.add(node);
      } else {
        other.add(node);
      }
    }
    return [...direct443, ...fronts, ...other];
  }

  /// Panel publishes RU front Reality on 2443–2445 (de/fi/bg mapped ports).
  static bool _isRuFrontPort(int port) => port >= 2443 && port <= 2499;

  /// Instant pick for connect. Do not TCP-probe here: waiting on host RTT (even
  /// in parallel) blocks TUN start for seconds. UI latency stays on
  /// [ServerLatencyMonitor]; failover still covers a dead endpoint after start.
  Future<TunnelNode> _pickNearBest(
    List<TunnelNode> nodes, {
    bool spreadLoad = true,
  }) async {
    if (nodes.length == 1) return nodes.first;
    if (nodes.first.kind == TunnelKind.hy2 ||
        nodes.first.kind == TunnelKind.tuic) {
      return nodes.first;
    }
    await _ensureLastGoodEndpointLoaded();
    final ranked = _preferPrimaryEndpoints(nodes);
    // Measured sticky: reuse SoftProbe-OK Reality host:port (e.g. RU front
    // when bare :443 is filtered). Not fronts-first — only a proven path.
    final goodEp = _lastGoodEndpoint;
    if (goodEp != null && ranked.first.kind == TunnelKind.reality) {
      final proven = ranked.where((node) {
        final port = node.port == 0 ? 443 : node.port;
        return node.countryId.toLowerCase() == goodEp.countryId &&
            node.host == goodEp.host &&
            port == goodEp.port;
      }).toList();
      if (proven.isNotEmpty) return proven.first;
    }
    final preferredPort = ranked.first.port == 0 ? 443 : ranked.first.port;
    var pool = ranked
        .where((node) => (node.port == 0 ? 443 : node.port) == preferredPort)
        .toList();
    if (pool.isEmpty) pool = ranked;

    if (pool.length == 1) return pool.first;

    // Prefer the last SoftProbe-OK country (fixes Auto sticky on a bad exit).
    final good = _lastGoodAutoCountryId?.toLowerCase();
    if (spreadLoad && good != null && good.isNotEmpty) {
      final preferred = pool
          .where((node) => node.countryId.toLowerCase() == good)
          .toList();
      if (preferred.isNotEmpty) {
        pool = preferred;
      }
    } else if (spreadLoad && pool.length > 1) {
      // Soft-avoid FI (VPSPay girl_round throttle) when another primary exists
      // and we have no proven last-good country yet.
      final withoutHot = pool
          .where((node) => node.countryId.toLowerCase() != 'fi')
          .toList();
      if (withoutHot.isNotEmpty) pool = withoutHot;
    }

    if (pool.length == 1) return pool.first;
    // Sticky: same account keeps the same country; accounts spread DE/FI/BG.
    return pool[_stickyIndex(pool.length)];
  }

  int _stickySeed() {
    final id = account.userId.trim();
    if (id.isNotEmpty) return id.hashCode;
    final url = (subscriptionUrl ?? '').trim();
    if (url.isNotEmpty) return url.hashCode;
    return 0;
  }

  int _stickyIndex(int length) {
    if (length <= 1) return 0;
    final seed = _stickySeed();
    if (seed == 0) return _autoPickRandom.nextInt(length);
    return seed.abs() % length;
  }

  static final _autoPickRandom = math.Random();

  TunnelNode _preferType(List<TunnelNode> nodes, List<TunnelKind> order) {
    for (final kind in order) {
      for (final node in _preferPrimaryEndpoints(
        nodes.where((item) => item.kind == kind).toList(),
      )) {
        return node;
      }
    }
    return nodes.first;
  }

  String _endpointKey(TunnelNode node) =>
      '${node.countryId}|${node.kind.name}|${node.host}|${node.port}';

  /// Same-country fallbacks: RU fronts before same-host self-steal, then other
  /// kinds. [tried] prevents 443↔2053 loops. Fronts-first matches sticky connect
  /// and TSPU paths where bare EU :443 / :2053 die while :2443–2445 still work.
  TunnelNode? _spareFor(TunnelNode node, [Set<String>? tried]) {
    final seen = tried ?? {_endpointKey(node)};
    final nodes = profile?.nodes ?? const <TunnelNode>[];
    final sameCountry = nodes
        .where((item) => item.countryId == node.countryId)
        .toList();

    // Reality: other hosts (RU fronts) before same-host self-steal (:2053).
    if (node.kind == TunnelKind.reality) {
      final sameHost = <TunnelNode>[];
      final otherHost = <TunnelNode>[];
      for (final item in sameCountry) {
        if (item.kind != TunnelKind.reality) continue;
        final key = _endpointKey(item);
        if (seen.contains(key)) continue;
        if (item.host == node.host) {
          sameHost.add(item);
        } else {
          otherHost.add(item);
        }
      }
      // Sticky among RU fronts so spare load splits across ru/ru2 per account.
      if (otherHost.length > 1) {
        final idx = _stickyIndex(otherHost.length);
        otherHost.insert(0, otherHost.removeAt(idx));
      }
      for (final candidate in [
        ...otherHost,
        ..._preferPrimaryEndpoints(sameHost),
      ]) {
        return candidate;
      }
    } else {
      for (final candidate in _preferPrimaryEndpoints(
        sameCountry
            .where(
              (item) =>
                  item.kind == node.kind && !seen.contains(_endpointKey(item)),
            )
            .toList(),
      )) {
        return candidate;
      }
    }

    // Auto: after Reality spares, try CDN/message once (CF path) before hopping
    // country. Skip gRPC/WS burn — SoftProbe false fails used to hang ~70s.
    if (_isAutoMode) {
      for (final candidate in sameCountry) {
        if (candidate.kind == TunnelKind.message &&
            !seen.contains(_endpointKey(candidate))) {
          return candidate;
        }
      }
      return null;
    }

    final order = _kindOrder();
    final start = order.indexOf(node.kind);
    if (start < 0) return null;
    for (final kind in order.skip(start + 1)) {
      for (final candidate in sameCountry) {
        if (candidate.kind == kind && !seen.contains(_endpointKey(candidate))) {
          return candidate;
        }
      }
    }
    return null;
  }

  String _failureText(Object error) {
    final raw = error is StateError
        ? error.message
        : error.toString().replaceFirst(RegExp(r'^Exception:?\s*'), '');
    var detail = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (detail.isEmpty || detail == 'no node') return strings.connectFailed;
    // Scrub hostnames, IPs, and local paths from sing-box / stderr noise.
    detail = detail
        .replaceAll(
          RegExp(
            r'(?:(?:\d{1,3}\.){3}\d{1,3})(?::\d+)?',
          ),
          '[addr]',
        )
        .replaceAll(
          RegExp(
            r'(?:[A-Za-z]:\\|/)(?:[^\s\\/]+[\\/])+[^\s]+',
          ),
          '[path]',
        )
        .replaceAll(
          RegExp(
            r'\b(?:[a-z0-9-]+\.)+(?:com|net|org|io|space|online|ru|dev)(?::\d+)?\b',
            caseSensitive: false,
          ),
          '[host]',
        );
    final short = detail.length > 240 ? '${detail.substring(0, 240)}…' : detail;
    return '${strings.connectFailed}\n$short';
  }

  /// Returns false when paywall should be shown.
  Future<bool> connect({bool userInitiated = true}) async {
    if (isBusy || isConnected) return true;
    final startupLoad = _startupSubscriptionLoad;
    if (startupLoad != null && !hasAccess) {
      await startupLoad.catchError((_) {});
      if (_disposed || isBusy || isConnected) return true;
    }
    if (subscriptionLoadFailed) {
      await reloadSubscription();
      if (subscriptionLoadFailed) {
        connectionState = VpnConnectionState.error;
        errorMessage = linkError ?? strings.linkOpenFailed;
        notifyListeners();
        // A network failure is not a reason to log in again or pay again.
        return true;
      }
      if (isBusy || isConnected) return true;
    }
    if (!hasAccess) {
      errorMessage = isKPaxSubscription || needsLink
          ? strings.subscriptionRequired
          : strings.providerExpired;
      notifyListeners();
      return false;
    }

    if (userInitiated) {
      _userStopped = false;
      _wantConnected = true;
      // One-tap: scrub vanished sticky (BG off) before picking a node.
      _scrubMissingCountrySticky();
      // Always keep a small budget for unexpected drops (Android/iOS); aggressive = more tries.
      _reconnectBudget = ReconnectGate.initialBudget(proSettings.reconnectPolicy);
    } else {
      // Network / launch auto-connect: arm reconnect the same as a manual start,
      // but never override an intentional user disconnect.
      if (_userStopped) return true;
      _wantConnected = true;
      if (_reconnectBudget <= 0) {
        _reconnectBudget =
            ReconnectGate.initialBudget(proSettings.reconnectPolicy);
      }
    }
    final epoch = ++_connectEpoch;
    connectionState = VpnConnectionState.connecting;
    errorMessage = null;
    _connectStartedAt = DateTime.now();
    _diagAttempt = 0;
    _armConnectHangWatchdog();
    notifyListeners();

    TunnelNode seed;
    try {
      seed = await _selectNode();
    } catch (error) {
      if (epoch != _connectEpoch || !_wantConnected) {
        _cancelConnectHangWatchdog();
        connectionState = VpnConnectionState.disconnected;
        errorMessage = null;
        notifyListeners();
        return true;
      }
      _cancelConnectHangWatchdog();
      _diagnostics.logConnectFail(error: error, errorCode: 'select');
      connectionState = VpnConnectionState.error;
      errorMessage = _failureText(error);
      notifyListeners();
      return true;
    }

    _armConnectHangWatchdog(node: seed);
    _diagnostics.logConnectStart(seed);

    try {
      final node = await _startWithFailover(seed);
      if (epoch != _connectEpoch || !_wantConnected) {
        try {
          await _service.disconnect();
        } catch (_) {}
        if (epoch == _connectEpoch) {
          _cancelConnectHangWatchdog();
          connectionState = VpnConnectionState.disconnected;
          connectedNode = null;
          errorMessage = null;
          notifyListeners();
        }
        return true;
      }
      await WindowsFirewall.clear();
      connectedNode = node;
      connectionState = VpnConnectionState.connected;
      uploadBytesPerSec = 0;
      downloadBytesPerSec = 0;
      uploadBytesTotal = 0;
      downloadBytesTotal = 0;
      _connectedAt = DateTime.now();
      final connectedMs = _connectStartedAt == null
          ? null
          : _connectedAt!.difference(_connectStartedAt!).inMilliseconds;
      _cancelConnectHangWatchdog();
      await _rememberGoodAutoCountry(node);
      await _rememberGoodEndpoint(node);
      _diagnostics.logConnectOk(
        node,
        attempt: _diagAttempt <= 0 ? 1 : _diagAttempt,
        connectedMs: connectedMs,
      );
      sessionDuration = Duration.zero;
      _sessionTimer?.cancel();
      _sessionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (_connectedAt == null) return;
        sessionDuration = DateTime.now().difference(_connectedAt!);
        notifyListeners();
      });
    } catch (e) {
      if (epoch != _connectEpoch || !_wantConnected) {
        _cancelConnectHangWatchdog();
        connectionState = VpnConnectionState.disconnected;
        connectedNode = null;
        errorMessage = null;
      } else {
        _cancelConnectHangWatchdog();
        _diagnostics.logConnectFail(
          error: e,
          errorCode: 'failover',
          attempt: _diagAttempt <= 0 ? null : _diagAttempt,
        );
        connectionState = VpnConnectionState.error;
        errorMessage = _failureText(e);
      }
    }
    notifyListeners();
    return true;
  }

  Future<void> disconnect() async {
    if (connectionState == VpnConnectionState.disconnected) return;
    // Second tap while already disconnecting: force UI reset (native may hang).
    if (connectionState == VpnConnectionState.disconnecting) {
      _forceDisconnectedUi();
      return;
    }
    final discNode = connectedNode;
    final discMs = _connectedAt == null
        ? null
        : DateTime.now().difference(_connectedAt!).inMilliseconds;
    final discUp = uploadBytesTotal;
    final discDown = downloadBytesTotal;
    _diagnostics.logDisconnect(
      node: discNode,
      connectedMs: discMs,
      upTotal: discUp,
      downTotal: discDown,
    );
    _userStopped = true;
    _wantConnected = false;
    _reconnectBudget = 0;
    _reconnectInFlight = false;
    _connectEpoch++;
    connectionState = VpnConnectionState.disconnecting;
    notifyListeners();

    try {
      await _service.disconnect().timeout(const Duration(seconds: 10));
      await WindowsFirewall.clear();
    } catch (_) {
      // Still clear UI — never leave the user stuck on disconnecting/connecting.
      try {
        await _service.disconnect().timeout(const Duration(seconds: 2));
      } catch (_) {}
    } finally {
      _forceDisconnectedUi();
    }
  }

  void _forceDisconnectedUi() {
    _cancelConnectHangWatchdog();
    _sessionTimer?.cancel();
    _sessionTimer = null;
    _connectedAt = null;
    _hangWatchNode = null;
    sessionDuration = Duration.zero;
    connectedNode = null;
    uploadBytesPerSec = 0;
    downloadBytesPerSec = 0;
    uploadBytesTotal = 0;
    downloadBytesTotal = 0;
    errorMessage = null;
    connectionState = VpnConnectionState.disconnected;
    notifyListeners();
  }

  Future<void> runNodeProbe() async {
    if (isProbing) return;
    isProbing = true;
    lastProbeResults = null;
    notifyListeners();
    try {
      final byCountry = <String, TunnelNode>{};
      for (final node in profile?.nodes ?? const <TunnelNode>[]) {
        if (node.kind == TunnelKind.message) continue;
        final current = byCountry[node.countryId];
        if (current == null ||
            _probeRank(node.kind) < _probeRank(current.kind)) {
          byCountry[node.countryId] = node;
        }
      }
      final results = <String, int>{};
      for (final node in byCountry.values) {
        final port = node.port == 0 ? 443 : node.port;
        results[node.countryName] = await measureTcp(node.host, port) ?? -1;
      }
      lastProbeResults = results;
    } finally {
      isProbing = false;
      notifyListeners();
    }
  }

  int _probeRank(TunnelKind kind) => switch (kind) {
    TunnelKind.reality => 0,
    TunnelKind.grpc => 1,
    TunnelKind.hy2 => 2,
    TunnelKind.tuic => 3,
    TunnelKind.message => 4,
    TunnelKind.tls => 5,
    TunnelKind.shadowsocks => 6,
    TunnelKind.wireguard => 7,
    TunnelKind.amneziaWg => 8,
  };

  static bool _looksLikeEmail(String raw) {
    final text = raw.trim();
    if (!text.contains('@') || text.startsWith('@')) return false;
    return RegExp(
      r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
    ).hasMatch(text);
  }

  Future<void> _persistSession() async {
    final locationId = appSettings.rememberLastCountry
        ? selectedLocation.id
        : ServerLocation.auto.id;
    await _repository.saveSessionPrefs(
      mode: userMode,
      locationMode: locationMode,
      locationId: locationId,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _loginEpoch++;
    _devicesEpoch++;
    _accountEpoch++;
    _cancelConnectHangWatchdog();
    _cancelDeferredAutoRefreshTimer();
    _sessionTimer?.cancel();
    _loginPoll?.cancel();
    _vpnStatusSub?.cancel();
    _trafficSub?.cancel();
    _diagnostics.dispose();
    super.dispose();
  }
}

class UiFlash {
  const UiFlash({required this.message, this.openAccount = false});

  final String message;
  final bool openAccount;
}
