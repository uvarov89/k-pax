import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stable app-reported device id (roadmap B6) — not exit-IP alone.
///
/// Brand-bound prefix so cross-brand re-admit is refused at the panel when
/// combined with token brand checks. No path separators / control chars.
class AppDeviceId {
  static const _k = 'app_device_id_v1';

  static Future<String> loadOrCreate({required String brandId}) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_k);
    if (existing != null && existing.isNotEmpty) return existing;
    final platform = kIsWeb
        ? 'web'
        : Platform.isAndroid
            ? 'android'
            : Platform.isIOS
                ? 'ios'
                : Platform.isWindows
                    ? 'windows'
                    : 'other';
    final rand = Random.secure().nextInt(1 << 32).toRadixString(16);
    final id = '${brandId}_${platform}_$rand';
    await prefs.setString(_k, id);
    return id;
  }
}
