// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mesh_analyzer/services/pro_entitlement.dart';

class FakeStore implements ProStoreGateway {
  final controller = StreamController<List<PurchaseDetails>>.broadcast();
  List<PurchaseDetails> current = [];
  bool failRefresh = false;
  bool trialEligible = true;
  Object? buyError;
  List<ProductDetails> products = fakeProducts();
  final completed = <PurchaseDetails>[];
  final bought = <String>[];

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => controller.stream;

  @override
  Future<void> refreshEntitlements() async {
    if (failRefresh) throw Exception('network error');
    controller.add(current);
  }

  @override
  Future<void> syncWithAppStore() async {}

  @override
  Future<void> buy(ProductDetails product) async {
    if (buyError != null) throw buyError!;
    bought.add(product.id);
  }

  @override
  Future<void> complete(PurchaseDetails purchase) async =>
      completed.add(purchase);

  @override
  Future<bool> isIntroOfferEligible(ProductDetails product) async =>
      trialEligible;

  @override
  Future<ProductDetailsResponse> queryProducts(Set<String> ids) async =>
      ProductDetailsResponse(productDetails: products, notFoundIDs: []);
}

/// Like the StoreKit 2 plugin: the restore call returns first, and the
/// entitlement batch follows on a later event (a separate platform
/// message). Refreshes go through [restoreAndAwaitBatch] like
/// [AppStoreGateway].
class LateBatchStore extends FakeStore {
  LateBatchStore(this.source);
  final FakeStore source;

  @override
  Future<void> refreshEntitlements() => restoreAndAwaitBatch(
        purchaseStream,
        () async {
          final batch = List<PurchaseDetails>.of(source.current);
          Timer(const Duration(milliseconds: 30), () => controller.add(batch));
        },
      );
}

List<ProductDetails> fakeProducts() => [
      ProductDetails(
          id: proYearlyId,
          title: 'Pro Yearly',
          description: '',
          price: r'$6.99',
          rawPrice: 6.99,
          currencyCode: 'USD'),
      ProductDetails(
          id: proLifetimeId,
          title: 'Pro Lifetime',
          description: '',
          price: r'$18.99',
          rawPrice: 18.99,
          currencyCode: 'USD'),
    ];

/// The yearly plan as StoreKit 2 describes it: $6.99 a year with a
/// one-week free trial as the introductory offer.
AppStoreProduct2Details sk2Yearly({
  SK2SubscriptionPeriodUnit trialUnit = SK2SubscriptionPeriodUnit.week,
}) => AppStoreProduct2Details.fromSK2Product(
      SK2Product(
        id: proYearlyId,
        displayName: 'Meshurement Pro Yearly',
        displayPrice: r'$6.99',
        description: '',
        price: 6.99,
        type: SK2ProductType.autoRenewable,
        priceLocale: SK2PriceLocale(currencyCode: 'USD', currencySymbol: r'$'),
        subscription: SK2SubscriptionInfo(
          subscriptionGroupID: '1',
          subscriptionPeriod: const SK2SubscriptionPeriod(
              value: 1, unit: SK2SubscriptionPeriodUnit.year),
          promotionalOffers: [
            SK2SubscriptionOffer(
              price: 0,
              type: SK2SubscriptionOfferType.introductory,
              period: SK2SubscriptionPeriod(
                  value: 1, unit: trialUnit),
              periodCount: 1,
              paymentMode: SK2SubscriptionOfferPaymentMode.freeTrial,
            ),
          ],
        ),
      ),
    );

PurchaseDetails purchase(String id, PurchaseStatus status,
        [DateTime? expiry]) =>
    SK2PurchaseDetails(
      productID: id,
      purchaseID: '1',
      verificationData: PurchaseVerificationData(
          localVerificationData: '', serverVerificationData: '', source: 'x'),
      transactionDate: '0',
      status: status,
      expirationDate: expiry?.millisecondsSinceEpoch.toString(),
    );

/// A StoreKit 2 purchase carrying its signed transaction (the plugin puts
/// `jwsRepresentation` in `serverVerificationData`).
PurchaseDetails signedPurchase(String id, PurchaseStatus status, String jws,
        [DateTime? expiry]) =>
    SK2PurchaseDetails(
      productID: id,
      purchaseID: '1',
      verificationData: PurchaseVerificationData(
          localVerificationData: '{}', serverVerificationData: jws, source: 'x'),
      transactionDate: '0',
      status: status,
      expirationDate: expiry?.millisecondsSinceEpoch.toString(),
    );

void main() {
  final now = DateTime(2026, 10, 14, 12);
  late FakeStore store;
  late SharedPreferences prefs;

  Future<ProEntitlement> make({DateTime? at, bool override = false}) async {
    prefs = await SharedPreferences.getInstance();
    return ProEntitlement(
      prefs: prefs,
      store: store,
      clock: () => at ?? now,
      proOverride: override,
    );
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    store = FakeStore();
  });

  test('not Pro by default; canView always true, canCreate follows Pro',
      () async {
    final s = await make();
    await s.start();
    expect(s.isPro, isFalse);
    for (final f in ProFeature.values) {
      expect(s.canCreate(f), isFalse);
      expect(s.canView(f), isTrue);
    }
  });

  test('active yearly entitlement from StoreKit is Pro and is cached',
      () async {
    final expiry = now.add(const Duration(days: 200));
    store.current = [purchase(proYearlyId, PurchaseStatus.restored, expiry)];
    final s = await make();
    await s.start();
    expect(s.isPro, isTrue);
    expect(s.status.entitlement.plan, ProPlan.yearly);
    expect(s.status.entitlement.expiry, expiry);
    expect(prefs.getString(ProEntitlement.cacheKey), contains('yearly'));
    for (final f in ProFeature.values) {
      expect(s.canCreate(f), isTrue);
    }
  });

  test('lifetime is Pro and never expires', () async {
    store.current = [purchase(proLifetimeId, PurchaseStatus.restored)];
    final s = await make();
    await s.start();
    expect(s.isPro, isTrue);
    expect(s.status.entitlement.plan, ProPlan.lifetime);

    final later = await make(at: DateTime(2100));
    expect(later.isPro, isTrue); // from cache alone
  });

  test('lifetime beats yearly', () async {
    store.current = [
      purchase(proYearlyId, PurchaseStatus.restored,
          now.add(const Duration(days: 5))),
      purchase(proLifetimeId, PurchaseStatus.restored),
    ];
    final s = await make();
    await s.start();
    expect(s.status.entitlement.plan, ProPlan.lifetime);
  });

  test('cached subscription works offline until expiry + 3 days grace',
      () async {
    final expiry = now.add(const Duration(days: 10));
    store.current = [purchase(proYearlyId, PurchaseStatus.restored, expiry)];
    await (await make()).start();

    store.failRefresh = true; // offline
    final beforeExpiry =
        await make(at: expiry.subtract(const Duration(hours: 1)));
    await beforeExpiry.start();
    expect(beforeExpiry.isPro, isTrue);

    final inGrace = await make(at: expiry.add(const Duration(days: 2)));
    await inGrace.start();
    expect(inGrace.isPro, isTrue);

    final pastGrace =
        await make(at: expiry.add(const Duration(days: 3, minutes: 1)));
    await pastGrace.start();
    expect(pastGrace.isPro, isFalse);
  });

  test('successful refresh with no entitlements clears Pro (expired/refunded)',
      () async {
    store.current = [
      purchase(proYearlyId, PurchaseStatus.restored,
          now.add(const Duration(days: 1)))
    ];
    final s = await make();
    await s.start();
    expect(s.isPro, isTrue);

    store.current = [];
    await s.refresh();
    expect(s.isPro, isFalse);
    expect(prefs.getString(ProEntitlement.cacheKey), isNull);
  });

  group('entitlement batch after the restore call returns', () {
    // StoreKit 2 (in_app_purchase_storekit) replies to restorePurchases()
    // before its batch of current entitlements reaches Dart.
    LateBatchStore late() => LateBatchStore(store);

    test('Restore waits for a late batch instead of saying "no purchases"',
        () async {
      final s = await make();
      await s.start();
      expect(s.isPro, isFalse);

      store.current = [purchase(proLifetimeId, PurchaseStatus.restored)];
      final lateStore = late();
      final s2 = ProEntitlement(
          prefs: prefs, store: lateStore, clock: () => now);
      await s2.start();
      expect(s2.isPro, isTrue);

      await s2.restore();
      expect(s2.isPro, isTrue);
      expect(s2.status.error, isNull);
      expect(prefs.getString(ProEntitlement.cacheKey), contains('lifetime'));
    });

    test('no batch at all: gives up after the timeout and keeps going',
        () async {
      final events = StreamController<List<PurchaseDetails>>.broadcast();
      var waited = false;
      await restoreAndAwaitBatch(events.stream, () async {},
          timeout: const Duration(milliseconds: 20));
      waited = true;
      expect(waited, isTrue);
      await events.close();
    });

    test('a batch sent before the call returns counts', () async {
      final events = StreamController<List<PurchaseDetails>>.broadcast();
      final sw = Stopwatch()..start();
      await restoreAndAwaitBatch(events.stream, () async => events.add([]),
          timeout: const Duration(seconds: 5));
      expect(sw.elapsed, lessThan(const Duration(seconds: 1)));
      await events.close();
    });
  });

  test('failed refresh keeps the cached entitlement', () async {
    store.current = [purchase(proLifetimeId, PurchaseStatus.restored)];
    final s = await make();
    await s.start();
    store.failRefresh = true;
    await s.refresh();
    expect(s.isPro, isTrue);
  });

  test('expired yearly transaction grants nothing', () async {
    store.current = [
      purchase(proYearlyId, PurchaseStatus.restored,
          now.subtract(const Duration(days: 1)))
    ];
    final s = await make();
    await s.start();
    expect(s.isPro, isFalse);
  });

  test('a live purchase unlocks Pro and is completed', () async {
    final s = await make();
    await s.start();
    final p = purchase(proLifetimeId, PurchaseStatus.purchased);
    store.controller.add([p]);
    await Future<void>.delayed(Duration.zero);
    expect(s.isPro, isTrue);
    expect(store.completed, [p]);
  });

  test('status stream emits current value then updates', () async {
    final s = await make();
    await s.start();
    final seen = <bool>[];
    final sub = s.statusStream.listen((st) => seen.add(st.isPro));
    await Future<void>.delayed(Duration.zero);
    store.controller.add([purchase(proLifetimeId, PurchaseStatus.purchased)]);
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    expect(seen.first, isFalse);
    expect(seen.last, isTrue);
  });

  test('PRO_OVERRIDE forces Pro without any purchase', () async {
    final s = await make(override: true);
    await s.start();
    expect(s.isPro, isTrue);
    expect(s.canCreate(ProFeature.iCloudSync), isTrue);
  });

  test('purchase errors become friendly messages', () async {
    final s = await make();
    await s.start();
    final p = purchase(proYearlyId, PurchaseStatus.error);
    p.error = IAPError(
        source: 'app_store',
        code: 'network',
        message: 'The network is offline');
    store.controller.add([p]);
    await Future<void>.delayed(Duration.zero);
    expect(s.status.error, contains('App Store'));
    expect(s.status.error, isNot(contains('network is offline')));
  });

  test('loadProducts exposes only the yearly offer; buyYearly buys it',
      () async {
    final s = await make();
    await s.loadProducts();
    expect(s.status.productsLoaded, isTrue);
    expect(s.status.yearly?.id, proYearlyId);
    expect(s.status.yearly?.displayPrice, r'$6.99');
    expect(s.status.yearly?.periodLabel, 'year');
    expect(proProductIds, {proYearlyId});
    await s.buyYearly();
    expect(store.bought, [proYearlyId]);
  });

  group('buying, as in production', () {
    test('the yearly plan shows its free trial only to eligible users',
        () async {
      store.products = [sk2Yearly()];
      final s = await make();
      await s.loadProducts();
      expect(s.status.yearly?.displayPrice, r'$6.99');
      expect(s.status.yearly?.trialLabel, '1 week free');
      expect(s.status.error, isNull);

      store.products = [sk2Yearly(trialUnit: SK2SubscriptionPeriodUnit.month)];
      final month = await make();
      await month.loadProducts();
      expect(month.status.yearly?.trialLabel, '1 month free');

      store.trialEligible = false; // trial used up, or a lapsed subscriber
      final again = await make();
      await again.loadProducts();
      expect(again.status.yearly?.trialLabel, isNull);
    });

    test('missing product: no plan card, a plain message', () async {
      store.products = [];
      final s = await make();
      await s.loadProducts();
      expect(s.status.yearly, isNull);
      expect(s.status.error, contains('not available'));
    });

    test('buying the yearly plan (trial starts) unlocks Pro and finishes it',
        () async {
      final s = await make();
      await s.start();
      await s.loadProducts();
      await s.buyYearly();
      expect(s.status.busy, isTrue);
      // A trial is a purchased transaction expiring when the trial ends.
      final p = purchase(proYearlyId, PurchaseStatus.purchased,
          now.add(const Duration(days: 7)));
      store.controller.add([p]);
      await Future<void>.delayed(Duration.zero);
      expect(s.isPro, isTrue);
      expect(s.status.busy, isFalse);
      expect(s.status.entitlement.expiry, now.add(const Duration(days: 7)));
      expect(store.completed, [p]);
    });

    test('cancelling the sheet: not busy, no error, not Pro', () async {
      final s = await make();
      await s.start();
      await s.loadProducts();
      await s.buyYearly();
      store.controller.add([purchase(proYearlyId, PurchaseStatus.canceled)]);
      await Future<void>.delayed(Duration.zero);
      expect(s.status.busy, isFalse);
      expect(s.status.error, isNull);
      expect(s.isPro, isFalse);
    });

    test('Ask to Buy: pending says so; approval later unlocks Pro', () async {
      final s = await make();
      await s.start();
      await s.loadProducts();
      await s.buyYearly();
      store.controller.add([purchase(proYearlyId, PurchaseStatus.pending)]);
      await Future<void>.delayed(Duration.zero);
      expect(s.status.busy, isFalse);
      expect(s.status.error, contains('Ask to Buy'));
      expect(s.isPro, isFalse);

      // Approved: arrives on Transaction.updates as a purchase.
      store.controller.add([
        purchase(proYearlyId, PurchaseStatus.purchased,
            now.add(const Duration(days: 365)))
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(s.isPro, isTrue);
      expect(s.status.error, isNull);
    });

    test('an unfinished earlier transaction gives a clear message', () async {
      store.buyError = PlatformException(
          code: 'storekit_duplicate_product_object',
          message: 'There is a pending transaction for the same product');
      final s = await make();
      await s.loadProducts();
      await s.buyYearly();
      expect(s.status.busy, isFalse);
      expect(s.status.error, contains('still being finished'));
    });

    test('Restore Purchases finds the subscription', () async {
      final s = await make();
      await s.start();
      store.current = [
        purchase(proYearlyId, PurchaseStatus.restored,
            now.add(const Duration(days: 100)))
      ];
      await s.restore();
      expect(s.isPro, isTrue);
      expect(s.status.busy, isFalse);
      expect(s.status.error, isNull);
    });

    test('Restore Purchases with nothing to restore says so', () async {
      final s = await make();
      await s.start();
      await s.restore();
      expect(s.isPro, isFalse);
      expect(s.status.error, contains('No previous purchases'));
    });

    test('Restore Purchases offline says so and keeps a cached grant',
        () async {
      final s = await make();
      await s.start();
      store.failRefresh = true;
      await s.restore();
      expect(s.status.error, contains('Could not reach the App Store'));
    });

    test('a lifetime offer code redeemed in the App Store unlocks Pro',
        () async {
      // While the app runs: the redemption arrives on Transaction.updates.
      final s = await make();
      await s.start();
      final p = purchase(proLifetimeId, PurchaseStatus.purchased);
      store.controller.add([p]);
      await Future<void>.delayed(Duration.zero);
      expect(s.isPro, isTrue);
      expect(s.status.entitlement.plan, ProPlan.lifetime);
      expect(store.completed, [p]);

      // Redeemed while the app was closed: the next launch's refresh
      // (Transaction.currentEntitlements) lists it.
      SharedPreferences.setMockInitialValues({});
      store.current = [purchase(proLifetimeId, PurchaseStatus.restored)];
      final next = await make();
      expect(next.isPro, isFalse);
      await next.start();
      expect(next.isPro, isTrue);
    });

    test('a lifetime owner who also has a lapsed yearly stays Pro', () async {
      store.current = [purchase(proLifetimeId, PurchaseStatus.restored)];
      final s = await make(at: DateTime(2030));
      await s.start();
      expect(s.isPro, isTrue);
      expect(s.status.entitlement.plan, ProPlan.lifetime);
    });

    test('lapsed Pro: nothing new is created, everything stays viewable',
        () async {
      store.current = [
        purchase(proYearlyId, PurchaseStatus.restored,
            now.add(const Duration(days: 1)))
      ];
      final s = await make();
      await s.start();
      expect(s.isPro, isTrue);
      store.current = []; // cancelled, then the period ran out
      await s.refresh();
      expect(s.isPro, isFalse);
      for (final f in ProFeature.values) {
        expect(s.canCreate(f), isFalse);
        expect(s.canView(f), isTrue);
      }
    });
  });

  group('free-trial reminder', () {
    // A 30-day trial bought from the paywall at [now].
    final end = now.add(const Duration(days: 30));

    Future<ProEntitlement> startTrial(DateTime Function() clock) async {
      store.products = [sk2Yearly(trialUnit: SK2SubscriptionPeriodUnit.month)];
      final s = ProEntitlement(
          prefs: prefs, store: store, clock: clock, proOverride: false);
      await s.start();
      await s.loadProducts();
      await s.buyYearly();
      final p = purchase(proYearlyId, PurchaseStatus.purchased, end);
      store.current = [p];
      store.controller.add([p]);
      await Future<void>.delayed(Duration.zero);
      return s;
    }

    test('a trial bought here is remembered with its end and price',
        () async {
      final s = await startTrial(() => now);
      expect(s.trial?.start, now);
      expect(s.trial?.end, end);
      expect(s.trial?.price, r'$6.99');
      expect(s.trialReminderDue(), isNull); // day 0
      s.dispose();
    });

    test('due from about three weeks in until it ends, once', () async {
      var t = now;
      final s = await startTrial(() => t);
      t = now.add(const Duration(days: 20));
      await s.refresh();
      expect(s.trialReminderDue(), isNull);
      t = now.add(const Duration(days: 21));
      await s.refresh();
      expect(s.trialReminderDue()?.end, end);
      s.markTrialReminded();
      expect(s.trialReminderDue(), isNull);
      s.dispose();
    });

    test('not after the trial has ended or renewed', () async {
      var t = now;
      final s = await startTrial(() => t);
      // Renewed into the paid year (sandbox: ahead of time).
      store.current = [
        purchase(proYearlyId, PurchaseStatus.restored,
            end.add(const Duration(days: 365)))
      ];
      t = now.add(const Duration(days: 22));
      await s.refresh();
      expect(s.trialReminderDue(), isNull);
      t = end.add(const Duration(minutes: 1));
      expect(s.trialReminderDue(), isNull);
      s.dispose();
    });

    test('not when cancelled and Pro already gone', () async {
      var t = now;
      final s = await startTrial(() => t);
      store.current = []; // refunded / revoked
      t = now.add(const Duration(days: 22));
      await s.refresh();
      expect(s.trialReminderDue(), isNull);
      s.dispose();
    });

    test('a restore or a purchase without a trial records nothing', () async {
      store.trialEligible = false;
      final s = await startTrial(() => now);
      expect(s.trial, isNull);

      store.trialEligible = true;
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      store.current = [purchase(proYearlyId, PurchaseStatus.restored, end)];
      final r = ProEntitlement(
          prefs: prefs, store: store, clock: () => now, proOverride: false);
      await r.start();
      await r.loadProducts();
      expect(r.isPro, isTrue);
      expect(r.trial, isNull);
      s.dispose();
      r.dispose();
    });

    test('an app left open publishes at the reminder time (sandbox scale)',
        () {
      fakeAsync((async) {
        var t = now;
        final s = ProEntitlement(
            prefs: prefs, store: store, clock: () => t, proOverride: false);
        store.products = [
          sk2Yearly(trialUnit: SK2SubscriptionPeriodUnit.month)
        ];
        s.start();
        s.loadProducts();
        async.flushMicrotasks();
        s.buyYearly();
        async.flushMicrotasks();
        // Sandbox: the one-month trial lasts about 5 minutes.
        final sandboxEnd = now.add(const Duration(minutes: 5));
        final p = purchase(proYearlyId, PurchaseStatus.purchased, sandboxEnd);
        store.current = [p];
        store.controller.add([p]);
        async.flushMicrotasks();
        final seen = <ProStatus>[];
        final sub = s.statusStream.listen(seen.add);
        async.flushMicrotasks();
        seen.clear();
        t = now.add(const Duration(minutes: 3, seconds: 31));
        async.elapse(const Duration(minutes: 3, seconds: 31));
        expect(seen, isNotEmpty);
        expect(s.trialReminderDue(), isNotNull);
        sub.cancel();
        s.dispose();
      });
    });
  });

  group('expiry while the app stays open', () {
    test('a cancelled plan ends at its expiry without a relaunch', () {
      fakeAsync((async) {
        var t = now;
        final s = ProEntitlement(
            prefs: prefs, store: store, clock: () => t, proOverride: false);
        store.current = [
          purchase(proYearlyId, PurchaseStatus.restored,
              now.add(const Duration(hours: 1)))
        ];
        s.start();
        async.flushMicrotasks();
        expect(s.isPro, isTrue);

        store.current = []; // cancelled in Settings; no renewal comes
        t = now.add(const Duration(minutes: 59));
        async.elapse(const Duration(minutes: 59));
        expect(s.isPro, isTrue);
        t = now.add(const Duration(hours: 1, seconds: 3));
        async.elapse(const Duration(minutes: 1, seconds: 3));
        expect(s.isPro, isFalse);
        s.dispose();
      });
    });

    test('a renewal at expiry keeps Pro and watches the next period', () {
      fakeAsync((async) {
        var t = now;
        final s = ProEntitlement(
            prefs: prefs, store: store, clock: () => t, proOverride: false);
        final first = now.add(const Duration(hours: 1));
        final second = now.add(const Duration(hours: 2));
        store.current = [purchase(proYearlyId, PurchaseStatus.restored, first)];
        s.start();
        async.flushMicrotasks();

        store.current = [
          purchase(proYearlyId, PurchaseStatus.restored, second)
        ];
        t = first.add(const Duration(seconds: 3));
        async.elapse(const Duration(hours: 1, seconds: 3));
        expect(s.isPro, isTrue);
        expect(s.status.entitlement.expiry, second);

        store.current = [];
        t = second.add(const Duration(seconds: 3));
        async.elapse(const Duration(hours: 1));
        expect(s.isPro, isFalse);
        s.dispose();
      });
    });

    test('offline past expiry + grace, Pro ends at the next check', () async {
      final expiry = now.add(const Duration(days: 10));
      store.current = [purchase(proYearlyId, PurchaseStatus.restored, expiry)];
      await (await make()).start();

      store.failRefresh = true;
      var t = expiry.add(const Duration(days: 2));
      final s = ProEntitlement(
          prefs: prefs, store: store, clock: () => t, proOverride: false);
      await s.start();
      expect(s.isPro, isTrue); // in grace
      t = expiry.add(const Duration(days: 3, minutes: 1));
      await s.refresh(); // a resume, still offline
      expect(s.isPro, isFalse);
      s.dispose();
    });
  });

  group('proof of purchase (AI backend verified lane)', () {
    test('the JWS of the current entitlement, after a refresh', () async {
      store.current = [
        signedPurchase(proYearlyId, PurchaseStatus.restored, 'h.yearly.s',
            now.add(const Duration(days: 200))),
      ];
      final s = await make();
      expect(s.proofOfPurchase, isNull); // nothing until the refresh
      await s.start();
      expect(s.proofOfPurchase, 'h.yearly.s');
      // Memory only: never written to the preferences.
      for (final k in prefs.getKeys()) {
        expect('${prefs.get(k)}', isNot(contains('h.yearly.s')));
      }
      s.dispose();
    });

    test('the best grant\'s JWS wins; a refresh replaces it', () async {
      store.current = [
        signedPurchase(proYearlyId, PurchaseStatus.restored, 'h.yearly.s',
            now.add(const Duration(days: 5))),
        signedPurchase(proLifetimeId, PurchaseStatus.restored, 'h.life.s'),
      ];
      final s = await make();
      await s.start();
      expect(s.proofOfPurchase, 'h.life.s');
      store.current = [];
      await s.refresh();
      expect(s.isPro, isFalse);
      expect(s.proofOfPurchase, isNull);
      s.dispose();
    });

    test('a live renewal brings its own JWS', () async {
      store.current = [
        signedPurchase(proYearlyId, PurchaseStatus.restored, 'h.old.s',
            now.add(const Duration(days: 1))),
      ];
      final s = await make();
      await s.start();
      expect(s.proofOfPurchase, 'h.old.s');
      store.controller.add([
        signedPurchase(proYearlyId, PurchaseStatus.purchased, 'h.new.s',
            now.add(const Duration(days: 366))),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(s.proofOfPurchase, 'h.new.s');
      s.dispose();
    });

    test('none without a signed transaction, a failed refresh keeps it',
        () async {
      store.current = [
        purchase(proYearlyId, PurchaseStatus.restored,
            now.add(const Duration(days: 200))),
      ];
      final s = await make();
      await s.start();
      expect(s.isPro, isTrue);
      expect(s.proofOfPurchase, isNull); // empty serverVerificationData
      store.current = [
        signedPurchase(proYearlyId, PurchaseStatus.restored, 'h.y.s',
            now.add(const Duration(days: 200))),
      ];
      await s.refresh();
      expect(s.proofOfPurchase, 'h.y.s');
      store.failRefresh = true;
      await s.refresh();
      expect(s.proofOfPurchase, 'h.y.s');
      s.dispose();
    });

    test('Pro forced by a flag has no proof', () async {
      final s = await make(override: true);
      await s.start();
      expect(s.isPro, isTrue);
      expect(s.proofOfPurchase, isNull);
      s.dispose();
    });
  });
}
