import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pulse_vpn/app/brand/app_brand.dart';
import 'package:pulse_vpn/core/models/app_settings.dart';
import 'package:pulse_vpn/core/models/connection_models.dart';
import 'package:pulse_vpn/core/models/split_tunnel.dart';
import 'package:pulse_vpn/core/models/subscription.dart';
import 'package:pulse_vpn/core/services/subscription_link.dart' show FetchedSubscription;
import 'package:pulse_vpn/core/security/kill_switch_capabilities.dart';

class SettingsRepository {
  /// Widget tests on Windows: Keystore/DPAPI plugin calls can hang the isolate.
  static bool preferPlaintextForTests = false;

  /// Brand-scoped storage key. Prevents K-Pax/X-Plm collisions when both apps
  /// share a Windows user profile / credential store. Legacy unprefixed keys
  /// remain readable as a one-shot migration (no user data deletion).
  static String brandKey(String key) => '${AppBrand.current.id}.$key';

  /// Whether write/delete may touch unscoped legacy secure keys. Historical
  /// vault entries belonged to K-Pax only; X-Plm must never wipe them.
  static bool get mayTouchLegacyUnscopedSecureKeys => AppBrand.current.isKpax;

  static const _kLanguage = 'language';
  static const _kTheme = 'theme';
  static const _kNotifications = 'notifications';
  static const _kAutoLaunch = 'auto_connect_launch';
  static const _kLaunchAtLogin = 'launch_at_login';
  static const _kAutoWifi = 'auto_connect_wifi';
  static const _kAutoMobile = 'auto_connect_mobile';
  static const _kRememberCountry = 'remember_last_country';
  static const _kDiagnostics = 'diagnostics_enabled';
  static const _kSplitMode = 'split_tunnel_mode';
  static const _kSplitPackages = 'split_tunnel_packages';
  static const _kUserMode = 'user_mode';
  static const _kLocationMode = 'location_mode';
  static const _kLocationId = 'location_id';
  /// Last country that SoftProbe accepted in Автовыбор (e.g. fi).
  static const _kLastGoodAutoCountry = 'last_good_auto_country';
  /// Last SoftProbe-OK Reality endpoint: `country|host|port` (measured sticky).
  static const _kLastGoodEndpoint = 'last_good_endpoint';
  static const _kProtocol = 'protocol';
  static const _kBypass = 'bypass';
  static const _kDns = 'dns_auto';
  static const _kKillSwitch = 'kill_switch';
  static const _kWinWfp = 'windows_experimental_wfp';
  static const _kIpv6 = 'ipv6';
  /// One-shot: old default IPv6=enabled leaked clearnet IPv6 / broke Telegram.
  static const _kIpv6TunFix = 'ipv6_tun_fix_v1';
  static const _kFallback = 'protocol_fallback';
  static const _kReconnect = 'reconnect_policy';
  static const _kDnsShield = 'dns_shield_mode';
  static const _kTrustedNets = 'trusted_network_ids';
  static const _kPauseTrusted = 'pause_vpn_on_trusted';
  static const _kUserId = 'user_id';
  static const _kReferralCode = 'referral_code';
  static const _kPlan = 'subscription_plan';
  static const _kTrialStarted = 'trial_started';
  static const _kAccessExpires = 'access_expires';
  static const _kReferralMonths = 'referral_months';
  static const _kFriendsConverted = 'friends_converted';
  static const _kDisplayName = 'display_name';
  static const _kSubscriptionUrl = 'subscription_url';
  static const _kSubscriptions = 'subscriptions';
  static const _kLoginSession = 'login_session';
  static const _kLoginChannel = 'login_channel';
  static const _kLoginBotUrl = 'login_bot_url';
  static const _kLoginHint = 'login_hint';
  static const _kLoginStarted = 'login_started_ms';
  static const _kLoginPublicId = 'login_public_id';
  static const _kDismissedHomeNotice = 'dismissed_home_notice_id';
  static const _kOnboardingSeen = 'onboarding_seen_v1';

  /// Soft home banner after Reality SNI rotation — bump id to show again later.
  static const homeRefreshNoticeId = 'reality_cdn_2026_11';

  static const _secureUrl = 'secure_subscription_url';
  static const _secureList = 'secure_subscriptions';
  static const _secureSubCache = 'secure_subscription_cache';
  static const _secureLoginSession = 'secure_login_session';
  static const _secureLoginMeta = 'secure_login_meta';

  final FlutterSecureStorage _secure = const FlutterSecureStorage(
    aOptions: AndroidOptions(),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
    wOptions: WindowsOptions(),
  );

  static const _secureTimeout = Duration(seconds: 2);

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  /// Legacy unscoped keys existed only under the historical K-Pax default.
  /// X-Plm must never inherit those values from a shared Windows credential
  /// vault. Subscription URLs are also host-checked before migration.
  bool _mayMigrateLegacySecureKey(String key, String? legacyValue) {
    if (!AppBrand.current.isKpax) return false;
    final value = (legacyValue ?? '').trim();
    if (value.isEmpty) return false;
    if (key == _secureUrl || key == _secureList) {
      return _secureValueBelongsToCurrentBrand(value);
    }
    // Login session meta: only migrate for K-Pax (never cross-brand).
    return true;
  }

  bool _secureValueBelongsToCurrentBrand(String raw) {
    final brand = AppBrand.current;
    try {
      if (raw.startsWith('[')) {
        final decoded = jsonDecode(raw);
        if (decoded is! List || decoded.isEmpty) return false;
        for (final item in decoded) {
          final url = item is Map
              ? (item['url']?.toString() ?? '')
              : item.toString();
          if (!_urlHostMatchesBrand(url, brand)) return false;
        }
        return true;
      }
      return _urlHostMatchesBrand(raw, brand);
    } catch (_) {
      return false;
    }
  }

  bool _urlHostMatchesBrand(String url, AppBrand brand) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || uri.host.isEmpty) return false;
    final host = uri.host.toLowerCase();
    return host == brand.host.toLowerCase() ||
        host == brand.subHost.toLowerCase() ||
        host.endsWith('.${brand.host.toLowerCase()}');
  }

  Future<String?> _secureRead(String key) async {
    if (preferPlaintextForTests) return null;
    try {
      final branded =
          await _secure.read(key: brandKey(key)).timeout(_secureTimeout);
      if (branded != null && branded.isNotEmpty) return branded;
      final legacy = await _secure.read(key: key).timeout(_secureTimeout);
      if (legacy == null || legacy.isEmpty) return null;
      if (!_mayMigrateLegacySecureKey(key, legacy)) return null;
      // Rewrite under the brand key so the next read never depends on legacy.
      try {
        await _secureWrite(key, legacy);
      } catch (_) {}
      return legacy;
    } catch (_) {
      return null;
    }
  }

  Future<void> _secureWrite(String key, String value) async {
    if (preferPlaintextForTests) {
      throw StateError('plaintext-only test host');
    }
    await _secure
        .write(key: brandKey(key), value: value)
        .timeout(_secureTimeout);
    // Drop legacy unscoped key only for the brand that owned it (K-Pax).
    // Never delete a key that another brand might still need on a shared vault
    // until that brand has its own branded value (X-Plm never reads legacy).
    if (mayTouchLegacyUnscopedSecureKeys) {
      try {
        await _secure.delete(key: key).timeout(_secureTimeout);
      } catch (_) {}
    }
  }

  Future<void> _secureDelete(String key) async {
    if (preferPlaintextForTests) return;
    try {
      await _secure.delete(key: brandKey(key)).timeout(_secureTimeout);
    } catch (_) {}
    // Mirror _secureWrite: unscoped legacy keys are K-Pax-only. X-Plm must
    // never wipe them on a shared Windows credential vault (logout/clear).
    if (!mayTouchLegacyUnscopedSecureKeys) return;
    try {
      await _secure.delete(key: key).timeout(_secureTimeout);
    } catch (_) {}
  }

  T _enumAt<T extends Enum>(List<T> values, int? index, T fallback) {
    if (index == null || index < 0 || index >= values.length) {
      return fallback;
    }
    return values[index];
  }

  Future<void> _wipePlaintextSubscriptions(SharedPreferences p) async {
    await p.remove(_kSubscriptionUrl);
    await p.remove(_kSubscriptions);
  }

  Future<void> _wipePlaintextLogin(SharedPreferences p) async {
    await p.remove(_kLoginSession);
    await p.remove(_kLoginChannel);
    await p.remove(_kLoginBotUrl);
    await p.remove(_kLoginHint);
    await p.remove(_kLoginPublicId);
    await p.remove(_kLoginStarted);
  }

  Future<AppSettings> loadAppSettings() async {
    final p = await _prefs;
    return AppSettings(
      language: AppLanguageLabel.fromCode(p.getString(_kLanguage)),
      // Light theme removed from product UI — always dark.
      theme: AppThemePreference.dark,
      notificationsEnabled: p.getBool(_kNotifications) ?? true,
      autoConnectOnLaunch: p.getBool(_kAutoLaunch) ?? false,
      launchAtLogin: p.getBool(_kLaunchAtLogin) ?? false,
      autoConnectOnWifi: p.getBool(_kAutoWifi) ?? false,
      autoConnectOnMobile: p.getBool(_kAutoMobile) ?? false,
      rememberLastCountry: p.getBool(_kRememberCountry) ?? true,
      diagnosticsEnabled: p.getBool(_kDiagnostics) ?? true,
      splitTunnelMode: SplitTunnelModeX.fromIndex(p.getInt(_kSplitMode)),
      splitTunnelPackages: p.getStringList(_kSplitPackages) ?? const [],
    );
  }

  Future<void> saveAppSettings(AppSettings settings) async {
    final p = await _prefs;
    await p.setString(_kLanguage, settings.language.code);
    await p.setString(_kTheme, 'dark');
    await p.setBool(_kNotifications, settings.notificationsEnabled);
    await p.setBool(_kAutoLaunch, settings.autoConnectOnLaunch);
    await p.setBool(_kLaunchAtLogin, settings.launchAtLogin);
    await p.setBool(_kAutoWifi, settings.autoConnectOnWifi);
    await p.setBool(_kAutoMobile, settings.autoConnectOnMobile);
    await p.setBool(_kRememberCountry, settings.rememberLastCountry);
    await p.setBool(_kDiagnostics, settings.diagnosticsEnabled);
    await p.setInt(_kSplitMode, settings.splitTunnelMode.index);
    await p.setStringList(_kSplitPackages, settings.splitTunnelPackages);
  }

  Future<ProSettings> loadProSettings() async {
    final p = await _prefs;
    if (p.getBool(_kIpv6TunFix) != true) {
      // Historical default was enabled (index 0). Force IPv4-via-VPN once.
      final raw = p.getInt(_kIpv6);
      if (raw == null || raw == Ipv6Mode.enabled.index) {
        await p.setInt(_kIpv6, Ipv6Mode.disabled.index);
      }
      await p.setBool(_kIpv6TunFix, true);
    }
    return ProSettings(
      protocol: _enumAt(
        TunnelProtocol.values,
        p.getInt(_kProtocol),
        TunnelProtocol.auto,
      ),
      bypassMode: _enumAt(
        BypassMode.values,
        p.getInt(_kBypass),
        BypassMode.auto,
      ),
      dnsAutomatic: p.getBool(_kDns) ?? true,
      windowsExperimentalWfp: p.getBool(_kWinWfp) ?? false,
      // Never hydrate true when the platform cannot fail-closed (P0.6).
      killSwitch: KillSwitchCapabilities.forceDisabled(
            windowsExperimentalWfp: p.getBool(_kWinWfp) ?? false,
          )
          ? false
          : (p.getBool(_kKillSwitch) ?? true),
      ipv6Mode: _enumAt(Ipv6Mode.values, p.getInt(_kIpv6), Ipv6Mode.disabled),
      protocolFallback: p.getBool(_kFallback) ?? true,
      reconnectPolicy: _enumAt(
        ReconnectPolicy.values,
        p.getInt(_kReconnect),
        ReconnectPolicy.normal,
      ),
      dnsShieldModeIndex: p.getInt(_kDnsShield) ?? 0,
      trustedNetworkIds: p.getStringList(_kTrustedNets) ?? const [],
      pauseVpnOnTrustedNetwork: p.getBool(_kPauseTrusted) ?? false,
    );
  }

  Future<void> saveProSettings(ProSettings settings) async {
    final p = await _prefs;
    await p.setInt(_kProtocol, settings.protocol.index);
    await p.setInt(_kBypass, settings.bypassMode.index);
    await p.setBool(_kDns, settings.dnsAutomatic);
    await p.setBool(_kKillSwitch, settings.killSwitch);
    await p.setBool(_kWinWfp, settings.windowsExperimentalWfp);
    await p.setInt(_kIpv6, settings.ipv6Mode.index);
    await p.setBool(_kFallback, settings.protocolFallback);
    await p.setInt(_kReconnect, settings.reconnectPolicy.index);
    await p.setInt(_kDnsShield, settings.dnsShieldModeIndex);
    await p.setStringList(_kTrustedNets, settings.trustedNetworkIds);
    await p.setBool(_kPauseTrusted, settings.pauseVpnOnTrustedNetwork);
  }

  Future<UserAccount?> loadAccount() async {
    final p = await _prefs;
    final userId = p.getString(_kUserId);
    final referral = p.getString(_kReferralCode);
    final trialMs = p.getInt(_kTrialStarted);
    final expiresMs = p.getInt(_kAccessExpires);
    if (userId == null ||
        referral == null ||
        trialMs == null ||
        expiresMs == null) {
      return null;
    }
    return UserAccount(
      userId: userId,
      referralCode: referral,
      plan: _enumAt(
        SubscriptionPlan.values,
        p.getInt(_kPlan),
        SubscriptionPlan.trial,
      ),
      trialStartedAt: DateTime.fromMillisecondsSinceEpoch(trialMs),
      accessExpiresAt: DateTime.fromMillisecondsSinceEpoch(expiresMs),
      referralMonthsEarned: p.getInt(_kReferralMonths) ?? 0,
      friendsConverted: p.getInt(_kFriendsConverted) ?? 0,
      displayName: p.getString(_kDisplayName) ?? 'Guest',
    );
  }

  Future<void> saveAccount(UserAccount account) async {
    final p = await _prefs;
    await p.setString(_kUserId, account.userId);
    await p.setString(_kReferralCode, account.referralCode);
    await p.setInt(_kPlan, account.plan.index);
    await p.setInt(
      _kTrialStarted,
      account.trialStartedAt.millisecondsSinceEpoch,
    );
    await p.setInt(
      _kAccessExpires,
      account.accessExpiresAt.millisecondsSinceEpoch,
    );
    await p.setInt(_kReferralMonths, account.referralMonthsEarned);
    await p.setInt(_kFriendsConverted, account.friendsConverted);
    await p.setString(_kDisplayName, account.displayName ?? 'Guest');
  }

  /// Last good body of an owned subscription. It holds node credentials, so it
  /// lives in secure storage only and is never mirrored to plaintext prefs.
  Future<void> saveSubscriptionCache(
    String url,
    FetchedSubscription fetched,
  ) async {
    try {
      await _secureWrite(
        _secureSubCache,
        jsonEncode({
          'url': url,
          'body': fetched.body,
          'userinfo': fetched.userinfo,
          'public_id': fetched.publicId,
          'title': fetched.title,
          'needs_email': fetched.needsEmailLink,
        }),
      );
    } catch (_) {}
  }

  /// The cached body, only when it was stored for exactly this [url].
  Future<FetchedSubscription?> loadSubscriptionCache(String url) async {
    final raw = await _secureRead(_secureSubCache);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['url'] != url) return null;
      final body = decoded['body']?.toString() ?? '';
      if (body.isEmpty) return null;
      return FetchedSubscription(
        body: body,
        userinfo: decoded['userinfo']?.toString(),
        publicId: decoded['public_id']?.toString(),
        title: decoded['title']?.toString(),
        needsEmailLink: decoded['needs_email'] == true,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> clearSubscriptionCache() => _secureDelete(_secureSubCache);

  Future<String?> loadSubscriptionUrl() async {
    final secure = await _secureRead(_secureUrl);
    if (secure != null && secure.isNotEmpty) {
      final p = await _prefs;
      if (p.containsKey(_kSubscriptionUrl) || p.containsKey(_kSubscriptions)) {
        await _wipePlaintextSubscriptions(p);
      }
      return secure;
    }

    final p = await _prefs;
    final legacy = p.getString(_kSubscriptionUrl);
    if (legacy == null || legacy.isEmpty) return null;
    await saveSubscriptionUrl(legacy);
    return legacy;
  }

  Future<void> saveSubscriptionUrl(String url) async {
    try {
      if (url.isEmpty) {
        await _secureDelete(_secureUrl);
      } else {
        await _secureWrite(_secureUrl, url);
      }
    } catch (_) {
      // Fall through to prefs only if secure storage is unavailable (tests).
      final p = await _prefs;
      await p.setString(_kSubscriptionUrl, url);
      return;
    }
    final p = await _prefs;
    await p.remove(_kSubscriptionUrl);
  }

  /// Saved links; the single link of older versions becomes the first entry.
  Future<List<SavedSubscription>> loadSubscriptions() async {
    final list = <SavedSubscription>[];
    var raw = await _secureRead(_secureList);

    final p = await _prefs;
    if (raw == null || raw.isEmpty) {
      raw = p.getString(_kSubscriptions);
    }

    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final item in decoded) {
            final saved = SavedSubscription.fromJson(item);
            if (saved != null && list.every((other) => other.url != saved.url)) {
              list.add(saved);
            }
          }
        }
      } catch (_) {}
    }

    final active = await loadSubscriptionUrl() ?? '';
    if (active.isNotEmpty && list.every((item) => item.url != active)) {
      list.insert(0, SavedSubscription(url: active));
    }

    if (list.isNotEmpty) {
      await saveSubscriptions(list);
    } else {
      await _wipePlaintextSubscriptions(p);
    }
    return list;
  }

  Future<void> saveSubscriptions(List<SavedSubscription> list) async {
    final encoded = jsonEncode([for (final item in list) item.toJson()]);
    try {
      if (list.isEmpty) {
        await _secureDelete(_secureList);
      } else {
        await _secureWrite(_secureList, encoded);
      }
      final p = await _prefs;
      await p.remove(_kSubscriptions);
    } catch (_) {
      final p = await _prefs;
      await p.setString(_kSubscriptions, encoded);
    }
  }

  Future<({AppUserMode mode, LocationMode locationMode, String locationId})>
      loadSessionPrefs() async {
    final p = await _prefs;
    return (
      mode: _enumAt(
        AppUserMode.values,
        p.getInt(_kUserMode),
        AppUserMode.simple,
      ),
      locationMode: _enumAt(
        LocationMode.values,
        p.getInt(_kLocationMode),
        LocationMode.auto,
      ),
      locationId: p.getString(_kLocationId) ?? 'auto',
    );
  }

  Future<void> saveSessionPrefs({
    required AppUserMode mode,
    required LocationMode locationMode,
    required String locationId,
  }) async {
    final p = await _prefs;
    await p.setInt(_kUserMode, mode.index);
    await p.setInt(_kLocationMode, locationMode.index);
    await p.setString(_kLocationId, locationId);
  }

  Future<String?> loadLastGoodAutoCountry() async {
    final p = await _prefs;
    final raw = (p.getString(_kLastGoodAutoCountry) ?? '').trim().toLowerCase();
    if (raw.isEmpty || raw == 'auto') return null;
    return raw;
  }

  Future<void> saveLastGoodAutoCountry(String? countryId) async {
    final p = await _prefs;
    final raw = (countryId ?? '').trim().toLowerCase();
    if (raw.isEmpty || raw == 'auto') {
      await p.remove(_kLastGoodAutoCountry);
      return;
    }
    await p.setString(_kLastGoodAutoCountry, raw);
  }

  /// Returns `(countryId, host, port)` of the last SoftProbe-OK Reality path.
  Future<({String countryId, String host, int port})?> loadLastGoodEndpoint() async {
    final p = await _prefs;
    final raw = (p.getString(_kLastGoodEndpoint) ?? '').trim();
    if (raw.isEmpty) return null;
    final parts = raw.split('|');
    if (parts.length != 3) return null;
    final countryId = parts[0].trim().toLowerCase();
    final host = parts[1].trim();
    final port = int.tryParse(parts[2].trim()) ?? 0;
    if (countryId.isEmpty || host.isEmpty || port <= 0) return null;
    return (countryId: countryId, host: host, port: port);
  }

  Future<void> saveLastGoodEndpoint({
    required String countryId,
    required String host,
    required int port,
  }) async {
    final p = await _prefs;
    final c = countryId.trim().toLowerCase();
    final h = host.trim();
    final portOr443 = port == 0 ? 443 : port;
    if (c.isEmpty || h.isEmpty || portOr443 <= 0) {
      await p.remove(_kLastGoodEndpoint);
      return;
    }
    await p.setString(_kLastGoodEndpoint, '$c|$h|$portOr443');
  }

  Future<
      ({
        String session,
        String channel,
        String? botUrl,
        String? hint,
        String? publicId,
        int startedMs,
      })?> loadPendingLogin() async {
    try {
      final session = await _secureRead(_secureLoginSession) ?? '';
      final metaRaw = await _secureRead(_secureLoginMeta) ?? '';
      if (session.isNotEmpty && metaRaw.isNotEmpty) {
        final meta = jsonDecode(metaRaw);
        if (meta is Map) {
          final startedMs = int.tryParse('${meta['startedMs']}') ?? 0;
          if (startedMs > 0) {
            final p = await _prefs;
            await _wipePlaintextLogin(p);
            return (
              session: session,
              channel: meta['channel']?.toString() ?? '',
              botUrl: meta['botUrl']?.toString(),
              hint: meta['hint']?.toString(),
              publicId: meta['publicId']?.toString(),
              startedMs: startedMs,
            );
          }
        }
      }
    } catch (_) {}

    final p = await _prefs;
    final session = p.getString(_kLoginSession) ?? '';
    final startedMs = p.getInt(_kLoginStarted) ?? 0;
    if (session.isEmpty || startedMs <= 0) return null;
    final pending = (
      session: session,
      channel: p.getString(_kLoginChannel) ?? '',
      botUrl: p.getString(_kLoginBotUrl),
      hint: p.getString(_kLoginHint),
      publicId: p.getString(_kLoginPublicId),
      startedMs: startedMs,
    );
    await savePendingLogin(
      session: pending.session,
      channel: pending.channel,
      botUrl: pending.botUrl,
      hint: pending.hint,
      publicId: pending.publicId,
      startedMs: pending.startedMs,
    );
    return pending;
  }

  Future<void> savePendingLogin({
    required String session,
    required String channel,
    String? botUrl,
    String? hint,
    String? publicId,
    required int startedMs,
  }) async {
    final meta = jsonEncode({
      'channel': channel,
      'botUrl': botUrl ?? '',
      'hint': hint ?? '',
      'publicId': publicId ?? '',
      'startedMs': startedMs,
    });
    try {
      await _secureWrite(_secureLoginSession, session);
      await _secureWrite(_secureLoginMeta, meta);
      final p = await _prefs;
      await _wipePlaintextLogin(p);
    } catch (_) {
      final p = await _prefs;
      await p.setString(_kLoginSession, session);
      await p.setString(_kLoginChannel, channel);
      await p.setString(_kLoginBotUrl, botUrl ?? '');
      await p.setString(_kLoginHint, hint ?? '');
      await p.setString(_kLoginPublicId, publicId ?? '');
      await p.setInt(_kLoginStarted, startedMs);
    }
  }

  Future<void> clearPendingLogin() async {
    try {
      await _secureDelete(_secureLoginSession);
      await _secureDelete(_secureLoginMeta);
    } catch (_) {}
    final p = await _prefs;
    await p.remove(_kLoginSession);
    await p.remove(_kLoginChannel);
    await p.remove(_kLoginBotUrl);
    await p.remove(_kLoginHint);
    await p.remove(_kLoginPublicId);
    await p.remove(_kLoginStarted);
  }

  Future<String?> loadDismissedHomeNoticeId() async {
    final p = await _prefs;
    return p.getString(_kDismissedHomeNotice);
  }

  Future<void> dismissHomeNotice(String id) async {
    final p = await _prefs;
    await p.setString(_kDismissedHomeNotice, id);
  }

  Future<bool> loadOnboardingSeen() async {
    final p = await _prefs;
    return p.getBool(_kOnboardingSeen) ?? false;
  }

  Future<void> markOnboardingSeen() async {
    final p = await _prefs;
    await p.setBool(_kOnboardingSeen, true);
  }
}
