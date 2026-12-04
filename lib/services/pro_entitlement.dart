// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'diag_log.dart';
import 'play_store_gateway.dart';

/// App Store product ids (see App Store Connect).
const proYearlyId = 'com.andybrunker.meshAnalyzer.pro.yearly';
const proLifetimeId = 'com.andybrunker.meshAnalyzer.pro.lifetime';

/// Only the yearly plan is queried for sale. The lifetime product is never
/// offered in the app; it exists so beta testers can redeem App Store offer
/// codes for it (redeemed in the App Store, not in the app).
const proProductIds = {proYearlyId};

/// Which store sells Pro on this device.
enum ProStoreKind { appStore, googlePlay, none }

/// Product ids per store, in one place.
///
/// Google Play ids may only use lowercase letters, digits, `_` and `.` and
/// must start with a lowercase letter or digit, so the App Store ids (with
/// the capital A of `meshAnalyzer`) can't be reused there. Play setup:
/// subscription [play] `.yearly` with base plan [playBasePlan] (1 year,
/// auto-renewing, $5.00) and offer [playTrialOffer] (free trial phase of
/// 1 month, eligibility "new customer acquisition"); one-time product [play]
/// `.lifetime`, never offered in the app, granted by Play promo codes.
@immutable
class ProProductIds {
  const ProProductIds._(this.store, this.yearly, this.lifetime);

  static const appStore =
      ProProductIds._(ProStoreKind.appStore, proYearlyId, proLifetimeId);
  static const play =
      ProProductIds._(ProStoreKind.googlePlay, playYearly, playLifetime);

  /// Google Play product ids.
  static const playYearly = 'pro_yearly';
  static const playLifetime = 'pro_lifetime';
  static const none =
      ProProductIds._(ProStoreKind.none, proYearlyId, proLifetimeId);

  /// Play base plan id of [play] `.yearly` (ids allow lowercase and `-`).
  static const playBasePlan = 'yearly';

  /// Play offer id of the 1-month free trial on [playBasePlan] (as on iOS).
  static const playTrialOffer = 'free-month';

  /// Play offer id of a paid introductory price on [playBasePlan] (e.g.
  /// $2.99 for the first year), used instead of [playTrialOffer] when
  /// that runs; other discounted offers (win-back) are never shown.
  static const playIntroOffer = 'intro-price';

  /// Android application id, for Play's "manage this subscription" link.
  static const playPackageName = 'com.plateaunerd.meshurement';

  final ProStoreKind store;
  final String yearly;
  final String lifetime;

  /// Queried for sale: the yearly plan only (lifetime is never offered).
  Set<String> get forSale => {yearly};

  /// The ids that go with [store].
  static ProProductIds of(ProStoreGateway store) => switch (store) {
        PlayStoreGateway() => play,
        NoStoreGateway() => none,
        _ => appStore,
      };

  /// "the App Store" / "Google Play", for messages.
  String get storeName => switch (store) {
        ProStoreKind.googlePlay => 'Google Play',
        _ => 'the App Store',
      };
}

/// Pro features. Creating new items of these kinds is gated; viewing and
/// exporting existing ones never is.
enum ProFeature {
  // Creating a rig profile is gated; viewing, editing, archiving and
  // selecting existing rigs, and the rig columns in CSV export, stay free
  // for lapsed users (roadmap: never hold data hostage).
  rigProfiles('More hardware profiles'),
  rigComparison('Compare sessions'),
  placementAdvisor('Node placement advisor'),
  coverageReport('PDF coverage report'),

  /// Unused: MeshCore radios are free since 2026-11-05. Kept so the enum's
  /// order and any stored names don't shift.
  meshCore('MeshCore nodes'),
  offlineMaps('Offline map packs'),
  iCloudSync('iCloud backup & sync'),
  aiAnalysis('AI analysis'),

  /// Planning and starting a guided test (all of them since 2026-11-19;
  /// before, two setups were free). Plans and results already made stay
  /// viewable, and a test under way can be finished. Also gates sharing a
  /// 3–4 setup comparison Field Report.
  guidedTests('Guided tests'),

  /// The recording on the lock screen and Dynamic Island (iOS). Checked
  /// when a session starts; out-of-range alerts stay free.
  liveActivity('Live Activity'),

  /// Was "Faster than recommended" (pings and base beacon below the
  /// airtime floor). Removed 2026-11-25 at Meshtastic LLC's request; kept,
  /// unused, so the enum order and any stored names don't shift (like
  /// [meshCore]). Never offered or listed.
  fasterIntervals('Faster than recommended'),

  /// Change the base's range setting or TX power from the phone, outside a
  /// guided test (Radio Setup → "Change the base from here"; Meshtastic).
  remoteBaseChange('Change the base from a distance'),

  /// Sharing a Field Report in the Pop, Bridge or Mission style (Night and
  /// Basic are free; every style can be previewed).
  reportStyles('Field Report styles'),

  /// A test mesh with two to six relay nodes (Node Setup → "Add a relay";
  /// one relay is free). Relays already set up are never locked.
  multipleRelays('Up to six relay nodes'),

  /// Importing a base log (`.meshlog`) on the walker's phone and the merged
  /// base report (test mesh T4). The logger itself and sharing a log stay
  /// free; logs already imported stay viewable after Pro lapses.
  baseLogImport('Base log import and report'),

  /// Network Mode's density view (nodes heard within ~500 m per 150 m
  /// cell). Drives recorded with Pro keep it after Pro lapses
  /// (`sessions.recorded_with_pro`, D3); drives recorded free never had it.
  networkDensity('Network density'),

  /// Network Mode's tap-to-filter: one node's receptions and density on
  /// the map. Same rule as [networkDensity].
  networkFilter('Network node filter');

  const ProFeature(this.title);
  final String title;
}

/// Hardware profiles a free user can have (not archived) at a time; more
/// need Pro (`ProFeature.rigProfiles`, Andy 2026-11-19).
const freeHardwareProfiles = 2;

/// `--dart-define=PRO_OVERRIDE=true` forces Pro in debug builds only.
const _proOverrideDefine = bool.fromEnvironment('PRO_OVERRIDE');

enum ProPlan { none, yearly, lifetime }

/// What the user is entitled to.
///
/// A [ProPlan.yearly] grant has either an [expiry] (App Store: StoreKit 2
/// gives the expiration date) or only [verifiedAt] (Google Play: the device
/// never learns the expiry; the subscription was present in the store's
/// list of current purchases at that time).
@immutable
class ProGrant {
  const ProGrant(this.plan, [this.expiry, this.verifiedAt]);

  /// A subscription the store confirmed as current at [at], expiry unknown.
  const ProGrant.verified(DateTime at)
      : plan = ProPlan.yearly,
        expiry = null,
        verifiedAt = at;

  static const none = ProGrant(ProPlan.none);
  static const lifetime = ProGrant(ProPlan.lifetime);

  final ProPlan plan;
  final DateTime? expiry;
  final DateTime? verifiedAt;

  /// Offline grace: a cached subscription is trusted until expiry + this.
  static const grace = Duration(days: 3);

  /// A subscription without a known expiry is trusted this long after the
  /// last refresh that confirmed it (every launch and resume refreshes;
  /// a refresh that fails, e.g. offline, leaves the cache alone).
  static const recheckWindow = Duration(days: 3);

  /// Until when a yearly grant is trusted; null for none/lifetime.
  DateTime? get trustedUntil => plan != ProPlan.yearly
      ? null
      : expiry?.add(grace) ?? verifiedAt?.add(recheckWindow);

  bool activeAt(DateTime now) => switch (plan) {
        ProPlan.none => false,
        ProPlan.lifetime => true,
        ProPlan.yearly => trustedUntil != null && now.isBefore(trustedUntil!),
      };

  /// "Oct 14, 2027" for a yearly grant with a known expiry, else null
  /// (Google Play doesn't tell the app; never show "until null").
  String? get untilLabel {
    final e = expiry;
    return plan == ProPlan.yearly && e != null
        ? DateFormat.yMMMd().format(e)
        : null;
  }

  Map<String, Object?> toJson() => {
        'plan': plan.name,
        if (expiry != null) 'expiryMs': expiry!.millisecondsSinceEpoch,
        if (verifiedAt != null)
          'verifiedMs': verifiedAt!.millisecondsSinceEpoch,
      };

  static ProGrant fromJson(Map<String, Object?> json) {
    final plan = ProPlan.values.asNameMap()[json['plan']] ?? ProPlan.none;
    final ms = json['expiryMs'];
    final vms = json['verifiedMs'];
    if (plan == ProPlan.yearly && (ms is int || vms is int)) {
      return ProGrant(
        plan,
        ms is int ? DateTime.fromMillisecondsSinceEpoch(ms) : null,
        vms is int ? DateTime.fromMillisecondsSinceEpoch(vms) : null,
      );
    }
    return plan == ProPlan.lifetime ? lifetime : none;
  }

  @override
  bool operator ==(Object other) =>
      other is ProGrant &&
      other.plan == plan &&
      other.expiry == expiry &&
      other.verifiedAt == verifiedAt;

  @override
  int get hashCode => Object.hash(plan, expiry, verifiedAt);
}

/// A free trial started from the paywall on this device, remembered so the
/// app can remind the user before it turns into a paid year (Andy
/// 2026-11-19: a popup about three weeks into the month). Trials started
/// elsewhere (another device, the App Store) are not known here.
@immutable
class ProTrial {
  const ProTrial({
    required this.start,
    required this.end,
    this.price,
    this.reminded = false,
  });

  final DateTime start;

  /// When the trial period ends and the first paid year starts.
  final DateTime end;

  /// Price of the year after it, e.g. "$6.99" (as offered at the purchase).
  final String? price;
  final bool reminded;

  /// Share of the trial after which the reminder shows: day 21 of a month
  /// ("three weeks in"), and proportionally in the sandbox, whose one-month
  /// trial lasts about 5 minutes.
  static const remindAfter = 0.7;

  DateTime get remindAt => start.add(Duration(
      milliseconds:
          (end.difference(start).inMilliseconds * remindAfter).round()));

  ProTrial markReminded() =>
      ProTrial(start: start, end: end, price: price, reminded: true);

  Map<String, Object?> toJson() => {
        'startMs': start.millisecondsSinceEpoch,
        'endMs': end.millisecondsSinceEpoch,
        if (price != null) 'price': price,
        'reminded': reminded,
      };

  static ProTrial? fromJson(Map<String, Object?> json) {
    final s = json['startMs'], e = json['endMs'];
    if (s is! int || e is! int) return null;
    final price = json['price'];
    return ProTrial(
      start: DateTime.fromMillisecondsSinceEpoch(s),
      end: DateTime.fromMillisecondsSinceEpoch(e),
      price: price is String ? price : null,
      reminded: json['reminded'] == true,
    );
  }
}

/// A plan for sale, free of any StoreKit types so the UI never imports them.
@immutable
class ProOffer {
  const ProOffer({
    required this.id,
    required this.displayPrice,
    required this.periodLabel,
    this.trialLabel,
    this.introPriceLabel,
  });

  final String id;

  /// Localized price, e.g. "$6.99".
  final String displayPrice;

  /// e.g. "year".
  final String periodLabel;

  /// Free trial the user is eligible for, e.g. "1 week free"; null if none.
  final String? trialLabel;

  /// A paid introductory price the user is eligible for instead of a free
  /// trial, e.g. "$2.99 for the first year"; null if none. Apple allows
  /// one introductory offer per subscription at a time, so at most one of
  /// [trialLabel] and this is set (Andy 2026-11-30: plumbing for a $2.99
  /// first-year special, switched on in App Store Connect, not in the app).
  final String? introPriceLabel;
}

/// Snapshot published on [ProEntitlement.statusStream].
@immutable
class ProStatus {
  const ProStatus({
    this.entitlement = ProGrant.none,
    this.isPro = false,
    this.busy = false,
    this.error,
    this.yearly,
    this.productsLoaded = false,
    this.store = ProStoreKind.appStore,
  });

  final ProGrant entitlement;
  final bool isPro;

  /// A purchase or restore is in flight.
  final bool busy;

  /// User-friendly message for the last failure, if any.
  final String? error;

  /// The yearly plan, once products have loaded.
  final ProOffer? yearly;
  final bool productsLoaded;

  /// Which store sells Pro here, so the paywall can name it.
  final ProStoreKind store;
}

/// The slice of StoreKit that [ProEntitlement] needs, so tests can fake it.
abstract class ProStoreGateway {
  Stream<List<PurchaseDetails>> get purchaseStream;
  Future<ProductDetailsResponse> queryProducts(Set<String> ids);

  /// Opens the store's purchase sheet; the result arrives on
  /// [purchaseStream]. Throws [ProPurchaseNotStarted] when the store refused
  /// to open it (then no result follows).
  Future<void> buy(ProductDetails product);

  /// Re-emits every *current* entitlement on [purchaseStream] (StoreKit 2:
  /// `Transaction.currentEntitlements`, which excludes expired and revoked
  /// ones) and completes once they have all been sent. No sign-in prompt.
  Future<void> refreshEntitlements();

  /// User-initiated restore: asks the App Store to sync (may prompt for
  /// the Apple ID); call [refreshEntitlements] afterwards.
  Future<void> syncWithAppStore();
  Future<void> complete(PurchaseDetails purchase);
  Future<bool> isIntroOfferEligible(ProductDetails product);

  /// The store for this platform: App Store on iOS (and macOS), Google Play
  /// on Android, none elsewhere.
  static ProStoreGateway forPlatform([TargetPlatform? platform]) {
    if (kIsWeb) return NoStoreGateway();
    return switch (platform ?? defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.macOS => AppStoreGateway(),
      TargetPlatform.android => PlayStoreGateway(),
      _ => NoStoreGateway(),
    };
  }
}

/// No store on this platform: nothing for sale, refresh keeps the cache.
class NoStoreGateway implements ProStoreGateway {
  @override
  Stream<List<PurchaseDetails>> get purchaseStream => const Stream.empty();

  @override
  Future<ProductDetailsResponse> queryProducts(Set<String> ids) async =>
      ProductDetailsResponse(productDetails: const [], notFoundIDs: [...ids]);

  @override
  Future<void> buy(ProductDetails product) async =>
      throw const ProStoreUnavailable('no store on this platform');

  @override
  Future<void> refreshEntitlements() async =>
      throw const ProStoreUnavailable('no store on this platform');

  @override
  Future<void> syncWithAppStore() async {}

  @override
  Future<void> complete(PurchaseDetails purchase) async {}

  @override
  Future<bool> isIntroOfferEligible(ProductDetails product) async => false;
}

class AppStoreGateway implements ProStoreGateway {
  AppStoreGateway([this._override]);
  final InAppPurchase? _override;

  // Lazy so constructing a ProEntitlement never touches the platform plugin.
  InAppPurchase get _iap => _override ?? InAppPurchase.instance;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _iap.purchaseStream;

  @override
  Future<ProductDetailsResponse> queryProducts(Set<String> ids) =>
      _iap.queryProductDetails(ids);

  // in_app_purchase has no separate subscription call; buyNonConsumable is
  // right for auto-renewable subscriptions too.
  @override
  Future<void> buy(ProductDetails product) => _iap.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: product));

  // in_app_purchase_storekit replies to restorePurchases() before the
  // batch of current entitlements reaches Dart (the batch is a separate
  // platform message sent from the main actor), so wait for it.
  @override
  Future<void> refreshEntitlements() =>
      restoreAndAwaitBatch(_iap.purchaseStream, _iap.restorePurchases);

  @override
  Future<void> syncWithAppStore() =>
      _iap.getPlatformAddition<InAppPurchaseStoreKitPlatformAddition>().sync();

  @override
  Future<void> complete(PurchaseDetails purchase) =>
      _iap.completePurchase(purchase);

  @override
  Future<bool> isIntroOfferEligible(ProductDetails product) async {
    if (product is! AppStoreProduct2Details) return false;
    return SK2Product.isIntroductoryOfferEligible(product.id);
  }
}

/// Runs [restore] and completes once a [purchases] batch has arrived since
/// it started, or [timeout] after [restore] returned (StoreKit 2 always
/// sends one batch, empty when nothing is owned, but possibly after the
/// call's own reply). A batch that arrives before [restore] returns counts.
/// Without the wait a Restore could say "no previous purchases" and drop
/// Pro until the late batch put it back.
Future<void> restoreAndAwaitBatch(
  Stream<List<PurchaseDetails>> purchases,
  Future<void> Function() restore, {
  Duration timeout = const Duration(seconds: 3),
}) async {
  final batch = Completer<void>();
  final sub = purchases.listen((_) {
    if (!batch.isCompleted) batch.complete();
  }, onError: (Object _) {});
  try {
    await restore();
    if (!batch.isCompleted) {
      await batch.future.timeout(timeout, onTimeout: () {
        DiagLog.instance.log('pro', 'no entitlement batch after restore');
      });
    }
    // Let the other listeners of the same event finish their synchronous
    // part (ProEntitlement collects the grants before any await).
    await Future<void>.value();
  } finally {
    await sub.cancel();
  }
}

/// The free trial the store advertises for [product], e.g. "1 week free",
/// or null when it has none (StoreKit 2 or Google Play details only).
String? introTrialLabel(ProductDetails product) {
  if (product is! AppStoreProduct2Details) return playTrialLabel(product);
  final offers = product.sk2Product.subscription?.promotionalOffers ?? const [];
  for (final o in offers) {
    if (o.type == SK2SubscriptionOfferType.introductory &&
        o.paymentMode == SK2SubscriptionOfferPaymentMode.freeTrial) {
      final n = o.period.value * o.periodCount;
      final unit = switch (o.period.unit) {
        SK2SubscriptionPeriodUnit.day => 'day',
        SK2SubscriptionPeriodUnit.week => 'week',
        SK2SubscriptionPeriodUnit.month => 'month',
        SK2SubscriptionPeriodUnit.year => 'year',
      };
      return '$n $unit${n == 1 ? '' : 's'} free';
    }
  }
  return null;
}

/// The paid introductory price the store advertises for [product], e.g.
/// "$2.99 for the first year" (pay up front) or "$0.99 a month for the
/// first 3 months" (pay as you go), or null when it has none or its offer
/// is a free trial ([introTrialLabel]).
String? introPriceLabel(ProductDetails product) {
  if (product is! AppStoreProduct2Details) return playIntroPriceLabel(product);
  final offers = product.sk2Product.subscription?.promotionalOffers ?? const [];
  for (final o in offers) {
    if (o.type != SK2SubscriptionOfferType.introductory ||
        o.paymentMode == SK2SubscriptionOfferPaymentMode.freeTrial) {
      continue;
    }
    final unit = switch (o.period.unit) {
      SK2SubscriptionPeriodUnit.day => 'day',
      SK2SubscriptionPeriodUnit.week => 'week',
      SK2SubscriptionPeriodUnit.month => 'month',
      SK2SubscriptionPeriodUnit.year => 'year',
    };
    final price = formatStorePrice(o.price,
        currencyCode: product.currencyCode,
        currencySymbol: product.currencySymbol);
    return introPriceText(
        price: price,
        unit: unit,
        unitsPerPeriod: o.period.value,
        periods: o.periodCount,
        upFront: o.paymentMode == SK2SubscriptionOfferPaymentMode.payUpFront);
  }
  return null;
}

/// [price] in the store's currency, e.g. "$2.99" or "¥400".
String formatStorePrice(double price,
    {required String currencyCode, String? currencySymbol}) {
  try {
    return NumberFormat.simpleCurrency(name: currencyCode).format(price);
  } catch (_) {
    return '${currencySymbol ?? currencyCode}${price.toStringAsFixed(2)}';
  }
}

/// "$2.99 for the first year", "$2.99 for the first 2 years" (pay up
/// front: one payment covers the whole intro) or "$0.99 a month for the
/// first 3 months" (pay as you go: [price] each period).
String introPriceText({
  required String price,
  required String unit,
  int unitsPerPeriod = 1,
  int periods = 1,
  required bool upFront,
}) {
  String span(int n) => n == 1 ? unit : '$n ${unit}s';
  final total = unitsPerPeriod * (periods < 1 ? 1 : periods);
  if (upFront) return '$price for the first ${span(total)}';
  final each = unitsPerPeriod == 1 ? 'a $unit' : 'every ${span(unitsPerPeriod)}';
  return '$price $each for the first ${span(total)}';
}

/// Pro entitlement and purchases.
///
/// Entitlement approach: StoreKit 2 verifies every transaction on device
/// (unverified ones are dropped natively), so there is no server. Truth is
/// `Transaction.currentEntitlements`, which in_app_purchase_storekit exposes
/// only via `restorePurchases()`: it emits each current (unexpired,
/// unrevoked) transaction, with its expiration date, on `purchaseStream` as
/// `restored`. [refresh] runs that at start and on every app resume and
/// REPLACES the entitlement with the result, so expiry and refunds are
/// noticed. Live `Transaction.updates` (purchases, renewals) arrive on the
/// same stream and are merged in. The result is cached in SharedPreferences;
/// offline, a cached subscription is trusted until expiry + 3 days and a
/// lifetime purchase never expires. If a refresh itself fails (offline)
/// the cache is kept untouched.
///
/// The one server that sees a purchase is the AI backend: each refresh
/// keeps the current transaction's JWS in memory ([proofOfPurchase]) and
/// `AiAccess` sends it with AI requests, where the Lambda verifies it
/// (tool/ai-analysis/README.md, "Verified access"). Pro in the app never
/// depends on that check.
///
/// Google Play ([PlayStoreGateway]) works the same way, except that a
/// subscription carries no expiry on device: a refresh that lists it
/// grants [ProGrant.verified] (trusted for [ProGrant.recheckWindow] after
/// that refresh), a refresh that doesn't clears it. Every PURCHASED Play
/// purchase is acknowledged via `complete` (restored ones too), since
/// Play refunds unacknowledged purchases after three days.
class ProEntitlement {
  ProEntitlement({
    required SharedPreferences prefs,
    ProStoreGateway? store,
    ProProductIds? productIds,
    DateTime Function()? clock,
    bool? proOverride,
  })  : _prefs = prefs,
        _store = store ?? ProStoreGateway.forPlatform(),
        _now = clock ?? DateTime.now,
        _override = proOverride ?? (kDebugMode && _proOverrideDefine) {
    _ids = productIds ?? ProProductIds.of(_store);
    _entitlement = _readCache();
    _status = _buildStatus();
  }

  static const cacheKey = 'pro_entitlement_v1';

  /// The trial started from the paywall ([ProTrial] JSON).
  static const trialKey = 'pro_trial_v1';

  final SharedPreferences _prefs;
  final ProStoreGateway _store;
  final DateTime Function() _now;
  final bool _override;
  late final ProProductIds _ids;

  final _controller = StreamController<ProStatus>.broadcast();
  StreamSubscription<List<PurchaseDetails>>? _sub;
  late ProGrant _entitlement;
  late ProStatus _status;

  // Entitlements collected during a refresh (null when none is running).
  List<ProGrant>? _collecting;

  // The App Store's signed transaction (JWS) behind each grant seen during
  // a refresh, and the one behind the current entitlement. Memory only.
  List<(ProGrant, String)>? _collectingProofs;
  String? _proof;
  String? _error;
  bool _busy = false;
  ProductDetails? _yearly;
  bool _trialEligible = false;
  bool _productsLoaded = false;

  ProStatus get status => _status;
  bool get isPro => _status.isPro;

  /// Current status, then every change.
  ///
  /// Subscribes to the changes in the same moment it emits the current
  /// value: an `async*` version (yield, then yield*) subscribed one
  /// microtask late and lost a change published in between, e.g. the
  /// paywall's product lookup answering at once, leaving its spinner up.
  Stream<ProStatus> get statusStream {
    StreamSubscription<ProStatus>? sub;
    late final StreamController<ProStatus> out;
    out = StreamController<ProStatus>(
      onListen: () {
        out.add(_status);
        sub = _controller.stream
            .listen(out.add, onError: out.addError, onDone: out.close);
      },
      onCancel: () => sub?.cancel(),
    );
    return out.stream;
  }

  bool canCreate(ProFeature feature) => isPro;

  /// The proof of the current Pro purchase for the AI backend's verified
  /// lane: the StoreKit 2 signed transaction (`jwsRepresentation`) of the
  /// entitlement, as the last refresh or purchase delivered it. Null when
  /// there is none (no purchase, Pro forced by a build flag or the demo,
  /// Google Play, or no refresh has finished since launch). Never
  /// persisted; the backend verifies it and does not store it.
  String? get proofOfPurchase => _override || !isPro ? null : _proof;

  /// The JWS a store purchase carries for server verification, or null.
  @visibleForTesting
  static String? proofOf(PurchaseDetails p) {
    if (p is GooglePlayPurchaseDetails) return null;
    final jws = p.verificationData.serverVerificationData;
    final parts = jws.split('.');
    return parts.length == 3 && parts.every((x) => x.isNotEmpty) ? jws : null;
  }

  static String? _proofFor(ProGrant g, Iterable<(ProGrant, String)> proofs) {
    for (final (grant, jws) in proofs) {
      if (grant == g) return jws;
    }
    return null;
  }

  /// Lapsed users keep seeing what they made.
  bool canView(ProFeature feature) => true;

  /// Start listening to purchases for the app's lifetime (must happen at
  /// launch so interrupted transactions and renewals are finished).
  Future<void> start() async {
    _started = true;
    _sub ??= _store.purchaseStream.listen(
      _onPurchases,
      onError: (Object e) => _setError(friendlyError(e)),
    );
    await refresh();
  }

  void dispose() {
    _expiryTimer?.cancel();
    _expiryTimer = null;
    _trialTimer?.cancel();
    _trialTimer = null;
    _started = false;
    _sub?.cancel();
    _controller.close();
  }

  /// Re-reads current entitlements from the store (see class docs).
  /// Returns false when the store couldn't be asked (cache kept).
  ///
  /// Overlapping calls (launch + resume, a resume during Restore) share one
  /// run: two runs would share [_collecting], and the first to finish could
  /// replace the entitlement with the second's still-empty list.
  Future<bool> refresh() {
    if (_override) return Future.value(true);
    return _refreshing ??= _refresh().whenComplete(() => _refreshing = null);
  }

  Future<bool>? _refreshing;

  Future<bool> _refresh() async {
    _lastRefreshError = null;
    _collecting = [];
    _collectingProofs = [];
    try {
      await _store.refreshEntitlements();
      // Let queued stream events from the native side drain (microtasks
      // only, so this also works under FakeAsync in widget tests).
      for (var i = 0; i < 5; i++) {
        await Future<void>.value();
      }
      final found = _collecting!;
      final best = _best(found);
      _proof = _proofFor(best, _collectingProofs!);
      // What the store reported on each check (renewals, lapses): without
      // it a lost Pro can't be told apart from an ended subscription.
      DiagLog.instance.log(
          'pro',
          'refresh: ${found.length} current '
              '[${found.map(_describe).join(', ')}] -> ${_describe(best)}');
      _setEntitlement(best, clearError: true);
      return true;
    } catch (e) {
      // Offline, store hiccup or no billing on this device: keep the
      // cached entitlement.
      debugPrint('Pro refresh failed: $e');
      DiagLog.instance.log('pro', 'refresh failed: $e');
      _lastRefreshError = e;
      // Re-derive isPro from the kept cache: past expiry + grace it ends.
      _publish();
      _scheduleExpiryCheck();
      return false;
    } finally {
      _collecting = null;
      _collectingProofs = null;
    }
  }

  Object? _lastRefreshError;

  Future<void> loadProducts() async {
    try {
      final r = await _store.queryProducts(_ids.forSale);
      _yearly = _find(r.productDetails, _ids.yearly);
      // Why the paywall has no plan (agreement, product state, sandbox)
      // is otherwise invisible on a tester's phone.
      DiagLog.instance.log(
          'pro',
          'products found=${r.productDetails.map((p) => p.id).join(',')} '
              'notFound=${r.notFoundIDs.join(',')}'
              '${r.error == null ? '' : ' error=${r.error!.code} ${r.error!.message}'}');
      _trialEligible =
          _yearly != null && await _store.isIntroOfferEligible(_yearly!);
      _productsLoaded = true;
      _error = r.error?.code == 'billing_unavailable'
          ? _unavailableMessage
          : r.error != null || (_yearly == null)
              ? 'Purchases are not available right now. Please try again '
                  'later.'
              : null;
    } catch (e) {
      DiagLog.instance.log('pro', 'products query failed: $e');
      _productsLoaded = true;
      _error = friendlyError(e, _ids.storeName);
    }
    _publish();
  }

  /// Buy the yearly plan (the only plan offered).
  Future<void> buyYearly() async {
    final y = _status.yearly;
    if (y == null) return;
    await buy(y);
  }

  Future<void> buy(ProOffer offer) async {
    final product = _yearly;
    if (product == null || product.id != offer.id) return;
    _busy = true;
    _error = null;
    _publish();
    try {
      // The result arrives on purchaseStream; _onPurchases clears busy.
      await _store.buy(product);
    } on ProPurchaseNotStarted {
      // Play refused to open its purchase sheet (most often: the account
      // already owns Pro but no refresh has seen it yet). Ask Play what the
      // account owns; only complain if that doesn't unlock Pro.
      await _refreshAfterRefusal();
      _busy = false;
      _error ??= _status.isPro
          ? null
          : 'Could not start the purchase with ${_ids.storeName}. Please '
              'try again.';
      _publish();
    } catch (e) {
      _busy = false;
      _error = friendlyError(e, _ids.storeName);
      _publish();
    }
  }

  /// Restore Purchases button.
  Future<void> restore() async {
    _busy = true;
    _error = null;
    _publish();
    try {
      await _store.syncWithAppStore();
      final ok = await refresh();
      final failure = _lastRefreshError;
      if (!ok && failure != null && !_status.isPro) {
        _error = failure is ProStoreUnavailable
            ? _unavailableMessage
            : friendlyError(failure, _ids.storeName);
      } else if (!_status.isPro) {
        _error = _ids.store == ProStoreKind.googlePlay
            ? 'No previous purchases were found for this Google account.'
            : 'No previous purchases were found for this Apple Account.';
      }
    } on ProStoreUnavailable {
      _error = _unavailableMessage;
    } catch (e) {
      _error = friendlyError(e, _ids.storeName);
    }
    _busy = false;
    _publish();
  }

  String get _unavailableMessage => _ids.store == ProStoreKind.googlePlay
      ? 'Google Play purchases are not available on this device. Install '
          'the app from Google Play and sign in to your Google account.'
      : 'Purchases are not available right now. Please try again later.';

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    final granted = <ProGrant>[];
    final proofs = <(ProGrant, String)>[];
    var alreadyOwned = false;
    // A purchase from our own sheet (not a renewal or a restore): if the
    // offer had a free trial, it has just started.
    final buying = _busy;
    DiagLog.instance.log(
        'pro',
        'purchases: ${purchases.map((p) => '${p.productID.split('.').last} '
            '${p.status.name}'
            '${p is SK2PurchaseDetails && p.expirationDate != null ? ' until ${DateTime.fromMillisecondsSinceEpoch(int.tryParse(p.expirationDate!) ?? 0)}' : ''}').join(', ')}');
    for (final p in purchases) {
      switch (p.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          final e = entitlementOf(p, _now(), _ids);
          if (e != null) {
            granted.add(e);
            final jws = proofOf(p);
            if (jws != null) proofs.add((e, jws));
            if (buying &&
                p.status == PurchaseStatus.purchased &&
                _trialEligible &&
                e.plan == ProPlan.yearly &&
                e.expiry != null) {
              _recordTrial(e.expiry!);
            }
          } else if (_isPending(p)) {
            _error = _pendingMessage;
          }
          _busy = false;
        case PurchaseStatus.pending:
          // The store's sheet has closed; the payment finishes later
          // (Play "slow" payment methods, Ask to Buy).
          _error = _pendingMessage;
          _busy = false;
        case PurchaseStatus.canceled:
          _busy = false;
        case PurchaseStatus.error:
          _busy = false;
          if (isAlreadyOwned(p.error)) {
            // Play: "you already own this" — the account has Pro that no
            // refresh has seen yet (bought on another phone, promo code).
            alreadyOwned = true;
          } else {
            _error = friendlyError(p.error, _ids.storeName);
          }
      }
    }
    // Record before completing: completing is a platform round trip (Play
    // acknowledge), and a refresh waiting on [_collecting] must not miss
    // these grants meanwhile.
    if (_collecting != null) {
      _collecting!.addAll(granted);
      _collectingProofs?.addAll(proofs);
      _publish();
    } else if (granted.isNotEmpty) {
      final best = _best([_entitlement, ...granted]);
      _proof = _proofFor(best, proofs) ?? (best == _entitlement ? _proof : null);
      _setEntitlement(best, clearError: true);
    } else {
      _publish();
    }
    for (final p in purchases) {
      // Required: unfinished StoreKit transactions are redelivered forever,
      // and Play refunds a purchase not acknowledged within three days.
      // Restored purchases are completed too (a Play purchase made while
      // the app was closed, or redeemed with a promo code, first shows up
      // in a restore).
      if (p.pendingCompletePurchase) {
        try {
          await _store.complete(p);
        } catch (e) {
          debugPrint('completePurchase failed: $e');
        }
      }
    }
    if (alreadyOwned) {
      await _refreshAfterRefusal();
      if (!_status.isPro) {
        _error = '${_ids.storeName} says this account already has Pro. Tap '
            'Restore Purchases.';
        _publish();
      }
    }
  }

  /// Refresh after the store refused a purchase; publishes the result.
  Future<void> _refreshAfterRefusal() async {
    await refresh();
    _publish();
  }

  /// The store says the account already owns the product (Play
  /// `ITEM_ALREADY_OWNED`, reported as "BillingResponse.itemAlreadyOwned").
  @visibleForTesting
  static bool isAlreadyOwned(Object? e) {
    final text = e is IAPError ? '${e.code} ${e.message} ${e.details}' : '$e';
    return text.toLowerCase().contains('itemalreadyowned');
  }

  String get _pendingMessage => _ids.store == ProStoreKind.googlePlay
      ? 'Payment is pending. Pro unlocks once Google Play confirms it.'
      : 'Waiting for approval (Ask to Buy). Pro unlocks once it is approved.';

  static bool _isPending(PurchaseDetails p) =>
      p is GooglePlayPurchaseDetails &&
      p.billingClientPurchase.purchaseState == PurchaseStateWrapper.pending;

  /// The entitlement a verified purchase grants, or null.
  @visibleForTesting
  static ProGrant? entitlementOf(PurchaseDetails p, DateTime now,
      [ProProductIds ids = ProProductIds.appStore]) {
    if (p is GooglePlayPurchaseDetails) return playGrantOf(p, ids, now);
    if (p.productID == ids.lifetime) return ProGrant.lifetime;
    if (p.productID == ids.yearly) {
      final ms =
          int.tryParse(p is SK2PurchaseDetails ? (p.expirationDate ?? '') : '');
      if (ms == null) return null;
      final expiry = DateTime.fromMillisecondsSinceEpoch(ms);
      return expiry.isAfter(now) ? ProGrant(ProPlan.yearly, expiry) : null;
    }
    return null;
  }

  static String _describe(ProGrant g) =>
      g.expiry == null ? g.plan.name : '${g.plan.name} until ${g.expiry}';

  static ProGrant _best(Iterable<ProGrant> all) {
    var best = ProGrant.none;
    for (final e in all) {
      if (e.plan == ProPlan.lifetime) return e;
      final until = e.trustedUntil;
      if (until == null) continue;
      if (best.plan == ProPlan.none || until.isAfter(best.trustedUntil!)) {
        best = e;
      }
    }
    return best;
  }

  ProGrant _readCache() {
    try {
      final raw = _prefs.getString(cacheKey);
      if (raw == null) return ProGrant.none;
      return ProGrant.fromJson(
          (jsonDecode(raw) as Map).cast<String, Object?>());
    } catch (_) {
      return ProGrant.none;
    }
  }

  void _setEntitlement(ProGrant e, {bool clearError = false}) {
    _entitlement = e;
    if (e.plan == ProPlan.none) _proof = null;
    if (clearError) _error = null;
    if (e.plan == ProPlan.none) {
      _prefs.remove(cacheKey);
    } else {
      _prefs.setString(cacheKey, jsonEncode(e.toJson()));
    }
    _publish();
    _scheduleExpiryCheck();
    _scheduleTrialReminder();
  }

  /// The free trial started from the paywall on this device, or null.
  ProTrial? get trial {
    try {
      final raw = _prefs.getString(trialKey);
      if (raw == null) return null;
      return ProTrial.fromJson(
          (jsonDecode(raw) as Map).cast<String, Object?>());
    } catch (_) {
      return null;
    }
  }

  void _recordTrial(DateTime end) {
    final t = ProTrial(
        start: _now(), end: end, price: _status.yearly?.displayPrice);
    _prefs.setString(trialKey, jsonEncode(t.toJson()));
    DiagLog.instance.log('pro', 'trial started, ends $end');
    _scheduleTrialReminder();
  }

  /// The trial to remind the user about now, or null: once, from
  /// [ProTrial.remindAt] until the trial ends, while Pro is still on that
  /// trial (a known expiry past the trial's end means it already renewed).
  ProTrial? trialReminderDue() {
    final t = trial;
    if (t == null || t.reminded || _override) return null;
    final now = _now();
    if (now.isBefore(t.remindAt) || !now.isBefore(t.end)) return null;
    final e = _entitlement;
    if (!_status.isPro || e.plan != ProPlan.yearly) return null;
    final expiry = e.expiry;
    if (expiry != null &&
        expiry.isAfter(t.end.add(const Duration(minutes: 1)))) {
      return null;
    }
    return t;
  }

  /// The reminder has been shown; never again for this trial.
  void markTrialReminded() {
    final t = trial;
    if (t == null) return;
    _prefs.setString(trialKey, jsonEncode(t.markReminded().toJson()));
  }

  Timer? _trialTimer;

  /// While running, republish at the reminder time so an app left open
  /// across it shows the popup (launch and resume publish anyway).
  void _scheduleTrialReminder() {
    _trialTimer?.cancel();
    _trialTimer = null;
    final t = trial;
    if (!_started || t == null || t.reminded) return;
    final wait = t.remindAt.difference(_now());
    if (wait.isNegative || wait > expiryWatchHorizon) return;
    _trialTimer = Timer(wait + const Duration(seconds: 1), () {
      _trialTimer = null;
      _publish();
    });
  }

  bool _started = false;
  Timer? _expiryTimer;

  /// How far ahead an expiry is watched with a timer. Launch and every
  /// resume refresh anyway; the timer is for an app left open across the
  /// moment (sandbox renews a yearly plan about every hour, and a
  /// cancelled one then simply ends).
  static const expiryWatchHorizon = Duration(days: 1);

  /// While running, refresh when the yearly plan's period ends (a renewal
  /// arrives or Pro ends) and republish when an offline grace runs out.
  void _scheduleExpiryCheck() {
    _expiryTimer?.cancel();
    _expiryTimer = null;
    final e = _entitlement;
    if (!_started || _override || e.plan != ProPlan.yearly) return;
    final now = _now();
    final expiry = e.expiry;
    final at =
        expiry != null && expiry.isAfter(now) ? expiry : e.trustedUntil;
    if (at == null || !at.isAfter(now)) return;
    final wait = at.difference(now);
    if (wait > expiryWatchHorizon) return;
    _expiryTimer = Timer(wait + const Duration(seconds: 2), () async {
      _expiryTimer = null;
      await refresh();
      _publish();
      _scheduleExpiryCheck();
    });
  }

  ProStatus _buildStatus() => ProStatus(
        entitlement: _entitlement,
        isPro: _override || _entitlement.activeAt(_now()),
        busy: _busy,
        error: _error,
        yearly: _offerOf(_yearly, _trialEligible),
        productsLoaded: _productsLoaded,
        store: _ids.store,
      );

  static ProOffer? _offerOf(ProductDetails? p, bool trialEligible) {
    if (p == null) return null;
    return ProOffer(
      id: p.id,
      displayPrice: playDisplayPrice(p),
      periodLabel: 'year',
      trialLabel: trialEligible ? introTrialLabel(p) : null,
      introPriceLabel: trialEligible ? introPriceLabel(p) : null,
    );
  }

  void _publish() {
    _status = _buildStatus();
    if (!_controller.isClosed) _controller.add(_status);
  }

  void _setError(String message) {
    _error = message;
    _busy = false;
    _publish();
  }

  static ProductDetails? _find(List<ProductDetails> l, String id) {
    for (final p in l) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Plain-language message for a purchase failure. [store] names the
  /// store ("the App Store" or "Google Play").
  static String friendlyError(Object? e, [String store = 'the App Store']) {
    final text = e is PlatformException
        ? '${e.code} ${e.message}'
        : e is IAPError
            ? '${e.code} ${e.message}'
            : '$e';
    final t = text.toLowerCase();
    if (t.contains('network') ||
        t.contains('offline') ||
        t.contains('connect') ||
        // Play: BillingResponse.serviceUnavailable / serviceTimeout.
        t.contains('serviceunavailable') ||
        t.contains('servicetimeout')) {
      return 'Could not reach $store. Check your connection and try again.';
    }
    if (t.contains('billing_unavailable') ||
        t.contains('billingunavailable') ||
        t.contains('itemunavailable')) {
      return 'Purchases through $store are not available on this device '
          'right now.';
    }
    if (t.contains('duplicate_product')) {
      // StoreKit 2 refuses a purchase while an earlier transaction for the
      // same product is unfinished; the app finishes it on the next launch.
      return 'An earlier purchase is still being finished. Close and reopen '
          'the app, then tap Restore Purchases.';
    }
    if (t.contains('itemalreadyowned')) {
      return 'You already have Pro. Tap Restore Purchases.';
    }
    if (t.contains('not_allowed') ||
        t.contains('not allowed') ||
        t.contains('restricted')) {
      return 'Purchases are turned off on this device (Screen Time or '
          'parental controls).';
    }
    if (t.contains('unverified') || t.contains('verif')) {
      return '${store[0].toUpperCase()}${store.substring(1)} could not verify '
          'this purchase. Please try again.';
    }
    return 'Something went wrong with $store. Please try again.';
  }
}
