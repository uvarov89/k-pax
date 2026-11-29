import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/app/brand/app_brand.dart';
import 'package:pulse_vpn/core/services/settings_repository.dart';

void main() {
  tearDown(() => AppBrand.debugReset(AppBrand.kpax));

  test('brandKey prefixes by current brand', () {
    AppBrand.debugReset(AppBrand.kpax);
    expect(SettingsRepository.brandKey('secure_subscription_url'),
        'kpax.secure_subscription_url');
    AppBrand.debugReset(AppBrand.xplm);
    expect(SettingsRepository.brandKey('secure_subscription_url'),
        'xplm.secure_subscription_url');
  });

  test('brand keys never collide across K-Pax and X-Plm', () {
    AppBrand.debugReset(AppBrand.kpax);
    final kpax = SettingsRepository.brandKey('secure_login_session');
    AppBrand.debugReset(AppBrand.xplm);
    final xplm = SettingsRepository.brandKey('secure_login_session');
    expect(kpax, isNot(equals(xplm)));
  });

  test('only K-Pax may touch legacy unscoped secure keys', () {
    AppBrand.debugReset(AppBrand.kpax);
    expect(SettingsRepository.mayTouchLegacyUnscopedSecureKeys, isTrue);
    AppBrand.debugReset(AppBrand.xplm);
    expect(SettingsRepository.mayTouchLegacyUnscopedSecureKeys, isFalse);
  });
}
