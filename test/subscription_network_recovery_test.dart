import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/app/brand/app_brand.dart';
import 'package:pulse_vpn/core/models/subscription.dart';
import 'package:pulse_vpn/core/services/settings_repository.dart';
import 'package:pulse_vpn/core/services/subscription_client.dart';
import 'package:pulse_vpn/core/services/subscription_link.dart';
import 'package:pulse_vpn/core/services/vpn_service.dart';
import 'package:pulse_vpn/core/state/vpn_controller.dart';

const url = 'https://x-plm.online/sub/demo';
const good = FetchedSubscription(
  body:
      'vless://11111111-1111-1111-1111-111111111111@203.0.113.10:443?security=reality&sni=example.com&pbk=pk&sid=ab&type=tcp#Germany',
  userinfo: 'upload=0; download=0; total=0; expire=4102444800',
);

class Repo extends SettingsRepository {
  String? dismissedHomeNoticeId;

  @override
  Future<void> saveAccount(UserAccount account) async {}

  @override
  Future<String?> loadDismissedHomeNoticeId() async => dismissedHomeNoticeId;

  @override
  Future<void> dismissHomeNotice(String id) async {
    dismissedHomeNoticeId = id;
  }
}

class SavingRepo extends Repo {
  UserAccount? saved;
  String? cachedUrl;
  FetchedSubscription? cached;

  @override
  Future<void> saveSubscriptionCache(
    String url,
    FetchedSubscription fetched,
  ) async {
    cachedUrl = url;
    cached = fetched;
  }

  @override
  Future<FetchedSubscription?> loadSubscriptionCache(String url) async =>
      cachedUrl == url ? cached : null;

  @override
  Future<void> clearSubscriptionCache() async {
    cachedUrl = null;
    cached = null;
  }

  @override
  Future<void> saveAccount(UserAccount account) async => saved = account;

  @override
  Future<void> saveSubscriptions(List<SavedSubscription> list) async {}

  @override
  Future<void> saveSubscriptionUrl(String url) async {}
}

class Client extends SubscriptionClient {
  Future<FetchedSubscription> Function() next = () async => good;
  @override
  Future<FetchedSubscription> fetch(Uri uri) => next();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Client client;
  late VpnController controller;
  setUp(() {
    client = Client();
    controller = VpnController(
      service: MockVpnService(),
      repository: Repo(),
      subscriptions: client,
    )..subscriptionUrl = url;
  });
  tearDown(() => controller.dispose());
  test(
    'mobile network failure keeps saved identity and retry is not a paywall',
    () async {
      client.next = () async =>
          throw const SocketException('mobile network unavailable');
      await controller.reloadSubscription();
      expect(controller.subscriptionUrl, url);
      expect(controller.needsLink, isFalse);
      expect(controller.subscriptionLoadFailed, isTrue);
      expect(await controller.connect(), isTrue);
      expect(controller.errorMessage, isNotNull);
      client.next = () async => good;
      await controller.reloadSubscription();
      expect(controller.hasAccess, isTrue);
      expect(controller.subscriptionUrl, url);
    },
  );
  test(
    'a temporary invalid response preserves the valid loaded profile',
    () async {
      await controller.reloadSubscription();
      final profile = controller.profile;
      client.next = () async =>
          throw const FormatException('temporary portal response');
      await controller.reloadSubscription();
      expect(controller.profile, same(profile));
      expect(controller.hasAccess, isTrue);
      expect(controller.needsLink, isFalse);
    },
  );
  test(
    'an older failed refresh cannot overwrite a newer successful response',
    () async {
      final stale = Completer<FetchedSubscription>();
      client.next = () => stale.future;
      final first = controller.reloadSubscription();
      client.next = () async => good;
      await controller.reloadSubscription();
      stale.completeError(const SocketException('old network failed'));
      await first;
      expect(controller.hasAccess, isTrue);
    },
  );
  test('explicit server rejection still revokes access', () async {
    await controller.reloadSubscription();
    client.next = () async => throw const SubscriptionRejected();
    await controller.reloadSubscription();
    expect(controller.hasAccess, isFalse);
    expect(controller.linkState, SubscriptionLinkState.expired);
    expect(controller.subscriptionUrl, url);
  });
  test(
    'launch auto-refresh skips network within cooldown after a successful load',
    () async {
      var fetches = 0;
      client.next = () async {
        fetches++;
        return good;
      };
      await controller.reloadSubscription();
      expect(fetches, 1);
      expect(controller.hasAccess, isTrue);
      await controller.maybeAutoRefreshSubscription();
      expect(fetches, 1);
      await controller.maybeAutoRefreshSubscription();
      expect(fetches, 1);
    },
  );
  test(
    'launch auto-refresh fetches once when ready without a recent success',
    () async {
      var fetches = 0;
      client.next = () async {
        fetches++;
        return good;
      };
      final now = DateTime.now();
      controller.linkState = SubscriptionLinkState.ready;
      controller.account = UserAccount(
        userId: 'XPLM-12345',
        referralCode: 'ref',
        plan: SubscriptionPlan.trial,
        trialStartedAt: now,
        accessExpiresAt: now.add(const Duration(days: 1)),
      );
      expect(controller.hasAccess, isTrue);
      await controller.maybeAutoRefreshSubscription();
      expect(fetches, 1);
      expect(controller.hasAccess, isTrue);
      await controller.maybeAutoRefreshSubscription();
      expect(fetches, 1);
    },
  );
  test(
    'offline launch arms one deferred retry that recovers when network returns',
    () async {
      var fetches = 0;
      client.next = () async {
        fetches++;
        throw const SocketException('offline at launch');
      };
      await controller.reloadSubscription();
      expect(controller.subscriptionLoadFailed, isTrue);
      expect(fetches, 1);

      await controller.maybeAutoRefreshSubscription();
      expect(fetches, 2);
      expect(controller.subscriptionLoadFailed, isTrue);

      client.next = () async {
        fetches++;
        return good;
      };
      await controller.onConnectivityRestored();
      expect(fetches, 3);
      expect(controller.hasAccess, isTrue);

      await controller.onConnectivityRestored();
      expect(fetches, 3);
    },
  );
  test(
    'resume auto-refresh respects cooldown after a successful load',
    () async {
      var fetches = 0;
      client.next = () async {
        fetches++;
        return good;
      };
      await controller.reloadSubscription();
      expect(fetches, 1);
      await controller.maybeAutoRefreshSubscription(
        trigger: SoftAutoRefreshTrigger.resume,
      );
      expect(fetches, 1);
    },
  );
  group('owned-brand stored expiry', () {
    const owned = 'https://sub.k-pax.space/s/abcdefghijklmnop1234';
    late SavingRepo repo;
    late Client ownedClient;
    late VpnController owner;
    setUp(() {
      AppBrand.debugReset();
      repo = SavingRepo();
      ownedClient = Client();
      final lapsed = DateTime.now().subtract(const Duration(days: 3));
      owner = VpnController(
        service: MockVpnService(),
        repository: repo,
        subscriptions: ownedClient,
      )
        ..subscriptionUrl = owned
        ..account = UserAccount(
          userId: 'KP-10020',
          referralCode: 'ref',
          plan: SubscriptionPlan.trial,
          trialStartedAt: lapsed,
          accessExpiresAt: lapsed,
        );
    });
    tearDown(() => owner.dispose());

    test('network failure with a lapsed stored date is not an expiry', () async {
      ownedClient.next = () async =>
          throw const SocketException('sub host throttled');
      await owner.reloadSubscription();
      expect(owner.isKPaxSubscription, isTrue);
      expect(owner.subscriptionLoadFailed, isTrue);
      expect(owner.account.hasAccess, isFalse);
      expect(owner.accessExpired, isFalse);
    });

    test('successful refresh stores the renewed expiry', () async {
      await owner.reloadSubscription();
      expect(owner.hasAccess, isTrue);
      expect(owner.accessExpired, isFalse);
      expect(repo.saved, isNotNull);
      expect(repo.saved!.accessExpiresAt, owner.account.accessExpiresAt);
      expect(repo.saved!.accessExpiresAt.isAfter(DateTime.now()), isTrue);
    });

    test('server rejection is an expiry', () async {
      ownedClient.next = () async => throw const SubscriptionRejected();
      await owner.reloadSubscription();
      expect(owner.accessExpired, isTrue);
    });

    test('cold start offline runs from the cached subscription', () async {
      await owner.reloadSubscription();
      expect(repo.cached, isNotNull);

      final cold = VpnController(
        service: MockVpnService(),
        repository: repo,
        subscriptions: ownedClient,
      )..subscriptionUrl = owned;
      addTearDown(cold.dispose);
      ownedClient.next = () async =>
          throw const SocketException('sub host throttled');
      await cold.reloadSubscription();
      expect(cold.hasAccess, isTrue);
      expect(cold.profile, isNotNull);
      expect(cold.subscriptionLoadFailed, isFalse);
      expect(cold.accessExpired, isFalse);
    });

    test('an expired cache is not used', () async {
      repo.cachedUrl = owned;
      repo.cached = const FetchedSubscription(
        body:
            'vless://11111111-1111-1111-1111-111111111111@203.0.113.10:443?security=reality&sni=example.com&pbk=pk&sid=ab&type=tcp#Germany',
        userinfo: 'upload=0; download=0; total=0; expire=1000000000',
      );
      ownedClient.next = () async =>
          throw const SocketException('sub host throttled');
      await owner.reloadSubscription();
      expect(owner.subscriptionLoadFailed, isTrue);
      expect(owner.hasAccess, isFalse);
    });

    test('a cache for another link is not used', () async {
      repo.cachedUrl = 'https://sub.k-pax.space/s/zzzzzzzzzzzzzzzzzzzz';
      repo.cached = good;
      ownedClient.next = () async =>
          throw const SocketException('sub host throttled');
      await owner.reloadSubscription();
      expect(owner.subscriptionLoadFailed, isTrue);
    });

    test('server rejection wipes the cache', () async {
      await owner.reloadSubscription();
      expect(repo.cached, isNotNull);
      ownedClient.next = () async => throw const SubscriptionRejected();
      await owner.reloadSubscription();
      expect(repo.cached, isNull);
    });
  });
  test(
    'resume auto-refresh fetches once when cooldown allows',
    () async {
      var fetches = 0;
      client.next = () async {
        fetches++;
        return good;
      };
      final now = DateTime.now();
      controller.linkState = SubscriptionLinkState.ready;
      controller.account = UserAccount(
        userId: 'XPLM-12345',
        referralCode: 'ref',
        plan: SubscriptionPlan.trial,
        trialStartedAt: now,
        accessExpiresAt: now.add(const Duration(days: 1)),
      );
      await controller.maybeAutoRefreshSubscription(
        trigger: SoftAutoRefreshTrigger.resume,
      );
      expect(fetches, 1);
      await controller.maybeAutoRefreshSubscription(
        trigger: SoftAutoRefreshTrigger.resume,
      );
      expect(fetches, 1);
    },
  );
}
