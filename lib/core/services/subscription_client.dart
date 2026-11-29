import 'dart:convert';
import 'dart:io';

import 'package:pulse_vpn/app/brand/app_brand.dart';
import 'package:pulse_vpn/core/services/reserve_client.dart';
import 'package:pulse_vpn/core/services/subscription_link.dart';

class SubscriptionClient {
  SubscriptionClient({
    ReserveClient? reserveClient,
    this.enableReserveFallback = true,
  }) : _reserve = reserveClient;

  final ReserveClient? _reserve;
  final bool enableReserveFallback;
  final Set<String> _seenReserveJtis = {};

  /// Brand + OS so panel admin can show Android / iOS / Windows.
  String get _ua {
    final brand = AppBrand.current.appName;
    if (Platform.isAndroid) return '$brand (Android)';
    if (Platform.isIOS) return '$brand (iOS)';
    if (Platform.isWindows) return '$brand (Windows)';
    if (Platform.isMacOS) return '$brand (macOS)';
    if (Platform.isLinux) return '$brand (Linux)';
    return brand;
  }

  Future<FetchedSubscription> fetch(Uri uri) async {
    try {
      return await _fetchOnce(uri);
    } on SubscriptionRejected {
      rethrow;
    } catch (primary) {
      if (!enableReserveFailover) rethrow;
      try {
        final alt = await _rewriteViaReserve(uri);
        if (alt == null || alt == uri) {
          rethrow;
        }
        return await _fetchOnce(alt);
      } catch (_) {
        // Preserve the original primary-host failure for diagnostics / UI.
        // Reserve-path errors must not mask why the subscription first failed.
        // ignore: use_rethrow_when_possible -- nested catch; rethrow would mask primary
        throw primary;
      }
    }
  }

  bool get enableReserveFailover => enableReserveFallback;

  /// Fetch signed reserve manifest and remap subscription URI onto a verified
  /// https base. Subscription token stays in the path only — never sent to
  /// the reserve manifest request.
  Future<Uri?> _rewriteViaReserve(Uri original) async {
    final brand = AppBrand.current;
    final reserve =
        _reserve ??
        ReserveClient(
          httpGet: _httpGetBody,
          seenJtis: _seenReserveJtis,
        );
    final manifest = await reserve.fetchVerified(
      manifestUrl: brand.reserveManifest(),
      expectedBrand: brand.brandId,
      minVersion: 1,
    );
    final base = ReserveClient.primaryApiBase(manifest);
    if (base == null) return null;
    final baseUri = Uri.parse(base);
    // Preserve /s/<token> path; only swap host. Refuse if original had userinfo.
    if (original.userInfo.isNotEmpty) {
      throw StateError('subscription: refuse URI with userinfo');
    }
    return original.replace(
      scheme: 'https',
      host: baseUri.host,
      port: baseUri.hasPort ? baseUri.port : null,
    );
  }

  Future<String> _httpGetBody(Uri url) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(url).timeout(
        const Duration(seconds: 15),
      );
      request.headers.set(HttpHeaders.userAgentHeader, _ua);
      // Explicitly no Authorization / Cookie — reserve must stay token-free.
      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw HttpException('reserve ${response.statusCode}');
      }
      return body;
    } finally {
      client.close(force: true);
    }
  }

  Future<FetchedSubscription> _fetchOnce(Uri uri) async {
    final client = HttpClient();
    try {
      final request = await client
          .getUrl(uri)
          .timeout(const Duration(seconds: 15));
      request.headers.set(HttpHeaders.userAgentHeader, _ua);
      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 20));
      // Bare 403 (CDN/WAF) must not wipe a working profile — only the panel's
      // explicit invalid-subscription body means SubscriptionRejected.
      if (body.contains('Подписка недействительна')) {
        throw const SubscriptionRejected();
      }
      if (response.statusCode != 200) {
        throw const HttpException('subscription');
      }
      return FetchedSubscription(
        body: body,
        userinfo: response.headers.value('subscription-userinfo'),
        publicId: AppBrand.current.isXplm
            ? (response.headers.value('x-xplm-id') ??
                  response.headers.value('x-kpax-id'))
            : (response.headers.value('x-kpax-id') ??
                  response.headers.value('x-xplm-id')),
        title: profileTitle(response.headers.value('profile-title')),
        webPage: providerPage(
          response.headers.value('profile-web-page-url') ??
              response.headers.value('support-url'),
        ),
        needsEmailLink:
            (response.headers.value('x-kpax-needs-email') ?? '') == '1',
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, dynamic>> _postJson(
    Uri uri,
    Map<String, Object?> payload,
  ) async {
    final client = HttpClient();
    try {
      final bytes = utf8.encode(jsonEncode(payload));
      final request = await client
          .postUrl(uri)
          .timeout(const Duration(seconds: 20));
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/json; charset=utf-8',
      );
      request.headers.set(HttpHeaders.userAgentHeader, _ua);
      request.contentLength = bytes.length;
      request.add(bytes);
      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 20));
      try {
        final decoded = jsonDecode(body);
        if (decoded is Map) {
          return {
            'status': response.statusCode,
            'body': Map<String, dynamic>.from(decoded),
          };
        }
      } catch (_) {
        // Non-JSON error pages (proxy/edge) — surface plain text when present.
      }
      final trimmed = body.trim();
      return {
        'status': response.statusCode,
        'body': <String, dynamic>{
          'error': trimmed.isEmpty
              ? 'Сервер вернул ошибку ${response.statusCode}.'
              : (trimmed.length > 240
                    ? '${trimmed.substring(0, 240)}…'
                    : trimmed),
        },
      };
    } finally {
      client.close(force: true);
    }
  }

  Future<AppStartResult> startWithContact(String contact) async {
    final brand = AppBrand.current;
    final result = await _postJson(brand.appStart(), {
      'contact': contact.trim(),
    });
    final status = result['status'] as int;
    final decoded = result['body'] as Map<String, dynamic>;
    if (status != 200) {
      return AppStartResult(
        created: false,
        publicId: '',
        expiresAt: 0,
        error: decoded['error']?.toString() ?? 'Не получилось выдать доступ.',
      );
    }
    final rawUrl = decoded['url']?.toString() ?? '';
    return AppStartResult(
      created: decoded['created'] == true,
      url: rawUrl.isEmpty ? null : brandSubscriptionUri(rawUrl),
      publicId: decoded['public_id']?.toString() ?? '',
      expiresAt: int.tryParse('${decoded['expires_at']}') ?? 0,
      active: decoded['active'] != false,
      channel: decoded['channel']?.toString(),
    );
  }

  Future<AppLoginResult> loginWithContact(String contact) async {
    final result = await _postJson(AppBrand.current.appLogin(), {
      'contact': contact.trim(),
    });
    final status = result['status'] as int;
    final decoded = result['body'] as Map<String, dynamic>;
    if (status != 200) {
      return AppLoginResult(
        session: '',
        channel: '',
        publicId: '',
        error: decoded['error']?.toString() ?? 'Не получилось начать вход.',
      );
    }
    return AppLoginResult(
      session: decoded['session']?.toString() ?? '',
      channel: decoded['channel']?.toString() ?? '',
      publicId: decoded['public_id']?.toString() ?? '',
      botUrl: decoded['bot_url']?.toString(),
      hint: decoded['hint']?.toString(),
      error: decoded['error']?.toString(),
      needsEmailLink: decoded['needs_email_link'] == true,
    );
  }

  Future<AppLoginStatus> confirmLoginCode(String session, String code) async {
    final result = await _postJson(AppBrand.current.appLoginCode(), {
      'session': session,
      'code': code.trim(),
    });
    final status = result['status'] as int;
    final decoded = result['body'] as Map<String, dynamic>;
    final rawUrl = decoded['url']?.toString() ?? '';
    if (status != 200 || decoded['status']?.toString() != 'ready') {
      return AppLoginStatus(
        status: decoded['status']?.toString() ?? 'error',
        error: decoded['error']?.toString() ?? 'Неверный код.',
      );
    }
    return AppLoginStatus(
      status: 'ready',
      url: rawUrl.isEmpty ? null : brandSubscriptionUri(rawUrl),
      publicId: decoded['public_id']?.toString(),
      expiresAt: int.tryParse('${decoded['expires_at']}'),
      active: decoded['active'] != false,
      needsEmailLink: decoded['needs_email_link'] == true,
    );
  }

  Future<String?> startLinkEmail(String subToken, String email) async {
    final result = await _postJson(AppBrand.current.appLinkEmail(), {
      'token': subToken,
      'email': email.trim(),
    });
    final status = result['status'] as int;
    final decoded = result['body'] as Map<String, dynamic>;
    if (status != 200 || decoded['ok'] != true) {
      return decoded['error']?.toString() ?? 'Не получилось отправить код.';
    }
    return null;
  }

  Future<String?> confirmLinkEmail(String subToken, String code) async {
    final result = await _postJson(AppBrand.current.appLinkEmailConfirm(), {
      'token': subToken,
      'code': code.trim(),
    });
    final status = result['status'] as int;
    final decoded = result['body'] as Map<String, dynamic>;
    if (status != 200 || decoded['ok'] != true) {
      return decoded['error']?.toString() ?? 'Неверный код.';
    }
    return null;
  }

  Future<List<ConnectedDeviceInfo>> fetchDevices(String token) async {
    final result = await _postJson(AppBrand.current.appDevices(), {
      'token': token,
    });
    if ((result['status'] as int) != 200) {
      throw const HttpException('devices');
    }
    final decoded = result['body'] as Map<String, dynamic>;
    final raw = decoded['devices'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map(
          (item) => ConnectedDeviceInfo(
            id: '${item['id'] ?? ''}',
            label: '${item['label'] ?? ''}',
            detail: '${item['detail'] ?? ''}',
            online: item['online'] == true,
          ),
        )
        .where((item) => item.id.isNotEmpty)
        .toList();
  }

  Future<bool> kickDevice(String token, String deviceId) async {
    final result = await _postJson(AppBrand.current.appDevicesKick(), {
      'token': token,
      'device_id': deviceId,
    });
    final status = result['status'] as int;
    final decoded = result['body'] as Map<String, dynamic>;
    return status == 200 && decoded['ok'] == true;
  }

  Future<AppLoginStatus> pollLoginStatus(String session) async {
    final result = await _postJson(AppBrand.current.appLoginStatus(), {
      'session': session,
    });
    final decoded = result['body'] as Map<String, dynamic>;
    final rawUrl = decoded['url']?.toString() ?? '';
    return AppLoginStatus(
      status: decoded['status']?.toString() ?? 'expired',
      url: rawUrl.isEmpty ? null : brandSubscriptionUri(rawUrl),
      publicId: decoded['public_id']?.toString(),
      expiresAt: int.tryParse('${decoded['expires_at']}'),
      active: decoded['active'] != false,
      error: decoded['error']?.toString(),
      needsEmailLink: decoded['needs_email_link'] == true,
    );
  }
}

class ConnectedDeviceInfo {
  const ConnectedDeviceInfo({
    required this.id,
    required this.label,
    required this.detail,
    required this.online,
  });

  final String id;
  final String label;
  final String detail;
  final bool online;
}
