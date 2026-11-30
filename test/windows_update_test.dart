import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/app/brand/app_brand.dart';
import 'package:pulse_vpn/core/services/windows_update.dart';

void main() {
  test('compares numeric versions and ignores a build suffix', () {
    expect(compareNumericVersions('1.0.8', '1.0.7'), 1);
    expect(compareNumericVersions('1.0.7', '1.0.8'), -1);
    expect(compareNumericVersions('1.0.8+10', '1.0.8'), 0);
    expect(compareNumericVersions('1.2', '1.2.0'), 0);
  });

  test('offers only a newer trusted installer', () {
    const current = '1.0.8';
    final newer = interpretWindowsUpdate(
      '{"version":"1.0.9","url":"https://github.com/uvarov89/k-pax/releases/download/v1.0.9-windows/K-Pax-Setup-1.0.9.exe"}',
      current,
    );
    expect(newer.status, WindowsUpdateStatus.newer);
    expect(newer.release?.version, '1.0.9');

    expect(
      interpretWindowsUpdate(
        '{"version":"1.0.8","url":"https://github.com/uvarov89/k-pax/releases/download/v1.0.8-windows/K-Pax-Setup-1.0.8.exe"}',
        current,
      ).status,
      WindowsUpdateStatus.current,
    );
    expect(
      interpretWindowsUpdate(
        '{"version":"1.0.9","url":"https://example.com/K-Pax-Setup.exe"}',
        current,
      ).status,
      WindowsUpdateStatus.unavailable,
    );
  });

  test('brand host allows only the download redirect path', () {
    expect(
      isTrustedWindowsSetupUrl(Uri.parse('https://k-pax.space/download/windows')),
      isTrue,
    );
    expect(
      isTrustedWindowsSetupUrl(Uri.parse('https://k-pax.space/evil.exe')),
      isFalse,
    );
    expect(
      isTrustedWindowsSetupBinaryUrl(
        Uri.parse(
          'https://github.com/uvarov89/k-pax/releases/download/v1.0.9-windows/K-Pax-Setup-1.0.9.exe',
        ),
      ),
      isTrue,
    );
    expect(
      isTrustedWindowsSetupBinaryUrl(
        Uri.parse('https://evil.example/K-Pax-Setup.exe'),
      ),
      isFalse,
    );
  });

  test('allows GitHub release CDN after a trusted Windows setup URL', () {
    const githubExe =
        'https://github.com/uvarov89/k-pax/releases/download/v1.0.81-windows/K-Pax-Setup-1.0.81.exe';
    const cdn =
        'https://release-assets.githubusercontent.com/github-production-release-asset/1234/abcd?sp=r';
    const objectsCdn =
        'https://objects.githubusercontent.com/github-production-release-asset/1234/abcd';

    expect(
      isTrustedWindowsSetupRedirectChain(
        Uri.parse(githubExe),
        [Uri.parse(cdn)],
      ),
      isTrue,
    );
    expect(
      isTrustedWindowsSetupRedirectChain(
        Uri.parse(githubExe),
        [Uri.parse(objectsCdn)],
      ),
      isTrue,
    );
    expect(
      isTrustedWindowsSetupRedirectChain(
        Uri.parse('https://k-pax.space/download/windows'),
        [Uri.parse(githubExe), Uri.parse(cdn)],
      ),
      isTrue,
    );
    // CDN alone is not a trusted initial URL / binary host.
    expect(isTrustedWindowsSetupUrl(Uri.parse(cdn)), isFalse);
    expect(isTrustedWindowsSetupBinaryUrl(Uri.parse(cdn)), isFalse);
    expect(
      isTrustedWindowsSetupRedirectChain(
        Uri.parse(githubExe),
        [Uri.parse('https://evil.example/github-production-release-asset/1/2')],
      ),
      isFalse,
    );
    // Cross-brand payload rejected for K-Pax.
    expect(
      isTrustedWindowsSetupRedirectChain(
        Uri.parse(
          'https://github.com/uvarov89/k-pax/releases/download/v1.0.81-xplm-windows/X-Plm-Setup-1.0.81.exe',
        ),
        [Uri.parse(cdn)],
      ),
      isFalse,
    );
  });

  test('X-Plm Windows accepts its CDN release and rejects K-Pax payloads', () {
    AppBrand.debugReset(AppBrand.xplm);
    addTearDown(() => AppBrand.debugReset(AppBrand.kpax));
    const cdn =
        'https://release-assets.githubusercontent.com/github-production-release-asset/7890/efgh';
    const xplmExe =
        'https://github.com/uvarov89/k-pax/releases/download/v1.0.81-xplm-windows/X-Plm-Setup-1.0.81.exe';
    expect(
      isTrustedWindowsSetupRedirectChain(
        Uri.parse('https://x-plm.online/download/windows'),
        [Uri.parse(xplmExe), Uri.parse(cdn)],
      ),
      isTrue,
    );
    expect(
      isTrustedWindowsSetupRedirectChain(
        Uri.parse(
          'https://github.com/uvarov89/k-pax/releases/download/v1.0.81-windows/K-Pax-Setup-1.0.81.exe',
        ),
        [Uri.parse(cdn)],
      ),
      isFalse,
    );
  });
}
