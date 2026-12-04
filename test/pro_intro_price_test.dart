// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// A paid introductory price on the yearly plan (Andy 2026-11-30: plumbing
// for a $2.99 first-year special, switched on in App Store Connect in
// place of the free trial): the label, and the paywall naming it with the
// price that follows.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';
import 'package:mesh_analyzer/providers.dart';
import 'package:mesh_analyzer/services/pro_entitlement.dart';
import 'package:mesh_analyzer/ui/screens/pro_paywall_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pro_entitlement_test.dart' show FakeStore;

AppStoreProduct2Details _yearly(List<SK2SubscriptionOffer> offers) =>
    AppStoreProduct2Details.fromSK2Product(SK2Product(
      id: proYearlyId,
      displayName: 'Meshurement Pro Yearly',
      displayPrice: r'$4.99',
      description: '',
      price: 4.99,
      type: SK2ProductType.autoRenewable,
      priceLocale: SK2PriceLocale(currencyCode: 'USD', currencySymbol: r'$'),
      subscription: SK2SubscriptionInfo(
        subscriptionGroupID: '1',
        subscriptionPeriod: const SK2SubscriptionPeriod(
            value: 1, unit: SK2SubscriptionPeriodUnit.year),
        promotionalOffers: offers,
      ),
    ));

SK2SubscriptionOffer _intro(double price, SK2SubscriptionOfferPaymentMode mode,
        {SK2SubscriptionPeriodUnit unit = SK2SubscriptionPeriodUnit.year,
        int count = 1}) =>
    SK2SubscriptionOffer(
      price: price,
      type: SK2SubscriptionOfferType.introductory,
      period: SK2SubscriptionPeriod(value: 1, unit: unit),
      periodCount: count,
      paymentMode: mode,
    );

class _Store extends FakeStore {
  _Store(this.product);
  final ProductDetails product;
  @override
  Future<ProductDetailsResponse> queryProducts(Set<String> ids) async =>
      ProductDetailsResponse(productDetails: [product], notFoundIDs: []);
}

void main() {
  test('label wording', () {
    expect(introPriceText(price: r'$2.99', unit: 'year', upFront: true),
        r'$2.99 for the first year');
    expect(
        introPriceText(price: r'$2.99', unit: 'year', periods: 2, upFront: true),
        r'$2.99 for the first 2 years');
    expect(
        introPriceText(
            price: r'$0.99', unit: 'month', periods: 3, upFront: false),
        r'$0.99 a month for the first 3 months');
    expect(formatStorePrice(2.99, currencyCode: 'USD'), r'$2.99');
  });

  test('StoreKit: a paid intro is named, a free trial is not', () {
    final upFront = _yearly(
        [_intro(2.99, SK2SubscriptionOfferPaymentMode.payUpFront)]);
    expect(introPriceLabel(upFront), r'$2.99 for the first year');
    expect(introTrialLabel(upFront), isNull);
    final monthly = _yearly([
      _intro(0.99, SK2SubscriptionOfferPaymentMode.payAsYouGo,
          unit: SK2SubscriptionPeriodUnit.month, count: 3)
    ]);
    expect(introPriceLabel(monthly), r'$0.99 a month for the first 3 months');
    final trial = _yearly([
      _intro(0, SK2SubscriptionOfferPaymentMode.freeTrial,
          unit: SK2SubscriptionPeriodUnit.month)
    ]);
    expect(introPriceLabel(trial), isNull);
    expect(introTrialLabel(trial), '1 month free');
  });

  testWidgets('paywall: intro price, then the yearly price, and Subscribe',
      (tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final s = ProEntitlement(
        prefs: prefs,
        store: _Store(_yearly(
            [_intro(2.99, SK2SubscriptionOfferPaymentMode.payUpFront)])),
        clock: () => DateTime(2026, 12, 1),
        proOverride: false);
    await tester.pumpWidget(ProviderScope(
      overrides: [proEntitlementProvider.overrideWithValue(s)],
      child: const MaterialApp(home: ProPaywallScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.text(r'$4.99 per year'), findsOneWidget);
    expect(find.text(r'$2.99 for the first year'), findsOneWidget);
    expect(find.text(r'then $4.99/year'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('plan_yearly_buy')),
            matching: find.text('Subscribe')),
        findsOneWidget);
    expect(find.textContaining('Starts with a free trial'), findsNothing);
    expect(
        find.textContaining(
            r'$4.99 per year after an introductory price of $2.99 for the '
            'first year'),
        findsOneWidget);
    s.dispose();
  });
}
