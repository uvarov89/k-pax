import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:pulse_vpn/app/brand/app_brand.dart';
import 'package:pulse_vpn/core/services/update_clearnet.dart';
import 'package:pulse_vpn/core/services/windows_update.dart';
import 'package:pulse_vpn/core/state/vpn_controller.dart';

var _checking = false;

class _SetupDownloadResult {
  const _SetupDownloadResult({this.file, this.failReason});
  final File? file;
  final String? failReason;
}

Future<_SetupDownloadResult> _downloadSetup(Uri url) async {
  final brand = AppBrand.current;
  final setupName =
      brand.isXplm ? 'X-Plm-Setup-update.exe' : 'K-Pax-Setup-update.exe';
  final file = File('${Directory.systemTemp.path}\\$setupName');
  final client = HttpClient()..autoUncompress = true;
  try {
    final request = await client
        .getUrl(url)
        .timeout(const Duration(seconds: 20));
    request.followRedirects = true;
    request.maxRedirects = 8;
    request.headers.set(HttpHeaders.userAgentHeader, brand.appName);
    final response = await request.close().timeout(const Duration(minutes: 5));
    if (response.statusCode != 200) {
      return _SetupDownloadResult(
        failReason: 'update_download_http_${response.statusCode}',
      );
    }
    // GitHub → release-assets.githubusercontent.com must be allowed (Android
    // already uses a redirect-chain check; final-host-only rejected CDN hops).
    if (!isTrustedWindowsSetupRedirectChain(
      url,
      response.redirects.map((hop) => hop.location),
    )) {
      return const _SetupDownloadResult(failReason: 'update_download_untrusted');
    }
    final sink = file.openWrite();
    await response.pipe(sink);
    await sink.close();
    if (!await file.exists() || await file.length() < 1024 * 100) {
      if (await file.exists()) await file.delete();
      return const _SetupDownloadResult(failReason: 'update_download_too_small');
    }
    return _SetupDownloadResult(file: file);
  } on SocketException {
    return const _SetupDownloadResult(failReason: 'update_download_network');
  } on TimeoutException {
    return const _SetupDownloadResult(failReason: 'update_download_timeout');
  } on HandshakeException {
    return const _SetupDownloadResult(failReason: 'update_download_tls');
  } catch (error) {
    // Type only — no URLs/tokens in diagnostics.
    return _SetupDownloadResult(
      failReason: 'update_download_${error.runtimeType}',
    );
  } finally {
    client.close(force: true);
  }
}

Future<bool> _applySetup(File file) async {
  try {
    await const MethodChannel(
      'kpax/window',
    ).invokeMethod<void>('launchInstaller', file.path);
    await const MethodChannel('kpax/window').invokeMethod<void>('quit');
    return true;
  } catch (_) {
    return false;
  }
}

Future<void> checkForWindowsUpdate(
  BuildContext context, {
  required bool manual,
}) async {
  if (_checking) return;
  _checking = true;
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final controller = context.read<VpnController>();
    final s = controller.strings;
    // Update hosts are direct-routed; disconnect only retries a failed fetch.
    if (!context.mounted) return;
    final info = await PackageInfo.fromPlatform();
    final lookup = await withUpdateNetworkRetry(
      controller,
      () => const WindowsUpdateCheck().lookup(info.version),
      failed: (v) => v.status == WindowsUpdateStatus.unavailable,
    );
    if (!context.mounted) return;
    switch (lookup.status) {
      case WindowsUpdateStatus.unavailable:
        controller.diagnostics.logUpdateFail(
          errorCode: lookup.failReason ?? 'update_check',
        );
        if (manual) {
          messenger?.showSnackBar(SnackBar(content: Text(s.updateCheckFailed)));
        }
        break;
      case WindowsUpdateStatus.current:
        if (manual) {
          messenger?.showSnackBar(SnackBar(content: Text(s.updateCurrent)));
        }
        break;
      case WindowsUpdateStatus.newer:
        final release = lookup.release;
        if (release == null) return;
        final install = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(s.updateTitle(release.version)),
            content: Text(s.updateBody),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(s.updateLater),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(s.updateNow),
              ),
            ],
          ),
        );
        if (install == true) {
          if (!context.mounted) return;
          messenger?.showSnackBar(SnackBar(content: Text(s.updateDownloading)));
          final download = await withUpdateNetworkRetry(
            context.read<VpnController>(),
            () => _downloadSetup(release.url),
            failed: (r) => r.file == null,
          );
          if (!context.mounted) return;
          final file = download.file;
          if (file == null) {
            controller.diagnostics.logUpdateFail(
              errorCode: download.failReason ?? 'update_download',
            );
            messenger?.showSnackBar(
              SnackBar(content: Text(s.updateApplyFailed)),
            );
            break;
          }
          final started = await _applySetup(file);
          if (!started) {
            controller.diagnostics.logUpdateFail(
              errorCode: 'update_install_launch_failed',
            );
            messenger?.showSnackBar(
              SnackBar(content: Text(s.updateApplyFailed)),
            );
          }
        }
        break;
    }
  } finally {
    _checking = false;
  }
}
