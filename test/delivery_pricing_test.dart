// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Automated tests for delivery pricing test.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:infinity/utils/delivery_pricing.dart';

void main() {
  group('defaults', () {
    test('match what place_order falls back to', () {
      expect(DeliveryPricing.defaults.freeThreshold, 299);
      expect(DeliveryPricing.defaults.baseFee, 29);
      expect(DeliveryPricing.defaults.perStore, isTrue);
    });

    test('keys are the platform_config keys place_order reads', () {
      expect(DeliveryPricing.keys, [
        'delivery.free_threshold',
        'delivery.base_fee',
        'delivery.charge_per_store',
      ]);
    });
  });

  group('feeForSubtotal', () {
    const pricing = DeliveryPricing();

    test('is free at and above the threshold', () {
      expect(pricing.feeForSubtotal(299), 0);
      expect(pricing.feeForSubtotal(1000), 0);
    });

    test('is the base fee below the threshold', () {
      expect(pricing.feeForSubtotal(298.99), 29);
      expect(pricing.feeForSubtotal(1), 29);
    });

    test('is nothing for an empty subtotal', () {
      expect(pricing.feeForSubtotal(0), 0);
      expect(pricing.feeForSubtotal(-5), 0);
    });
  });

  group('feeForSellerSubtotals', () {
    test('charges per seller by default', () {
      const pricing = DeliveryPricing();
      expect(pricing.feeForSellerSubtotals([100, 100, 100]), 87);
      expect(pricing.feeForSellerSubtotals([300, 100]), 29);
      expect(pricing.feeForSellerSubtotals([300, 400]), 0);
      expect(pricing.feeForSellerSubtotals(const []), 0);
    });

    test('charges once per cart when perStore is off', () {
      const pricing = DeliveryPricing(perStore: false);
      expect(pricing.feeForSellerSubtotals([100, 100, 100]), 0);
      expect(pricing.feeForSellerSubtotals([100, 100]), 29);
      expect(pricing.feeForSellerSubtotals(const []), 0);
    });
  });

  group('fromConfigRows', () {
    test('reads numeric_value, value and the per-store flag', () {
      final pricing = DeliveryPricing.fromConfigRows([
        {'key': 'delivery.free_threshold', 'numeric_value': 499},
        {'key': 'delivery.base_fee', 'numeric_value': null, 'value': '39'},
        {'key': 'delivery.charge_per_store', 'value': 'false'},
      ]);
      expect(pricing.freeThreshold, 499);
      expect(pricing.baseFee, 39);
      expect(pricing.perStore, isFalse);
    });

    test('keeps the defaults for missing or malformed rows', () {
      final pricing = DeliveryPricing.fromConfigRows([
        {'key': 'delivery.base_fee', 'value': 'free'},
        {'key': 'delivery.free_threshold', 'numeric_value': -1},
        {'key': 'delivery.charge_per_store', 'value': 'maybe'},
        {'key': 'something.else', 'numeric_value': 5},
      ]);
      expect(pricing.freeThreshold, 299);
      expect(pricing.baseFee, 29);
      expect(pricing.perStore, isTrue);
    });

    test('with no rows is the defaults', () {
      final pricing = DeliveryPricing.fromConfigRows(const []);
      expect(pricing.freeThreshold, DeliveryPricing.defaults.freeThreshold);
      expect(pricing.baseFee, DeliveryPricing.defaults.baseFee);
      expect(pricing.perStore, DeliveryPricing.defaults.perStore);
    });
  });

  group('the three readers agree', () {
    test('create-razorpay-order reads the same platform_config keys', () {
      final src = File('supabase/functions/create-razorpay-order/index.ts')
          .readAsStringSync();
      for (final key in DeliveryPricing.keys) {
        expect(src, contains(key));
      }
      expect(src, contains('platform_config'));
      expect(src, contains('perStore'));
    });

    test('the app loads pricing once a user is signed in', () {
      final router = File('lib/screens/root_router.dart').readAsStringSync();
      expect(router, contains('OrderProvider.loadPricing()'));
      final orders = File('lib/providers/order_provider.dart')
          .readAsStringSync();
      expect(orders, contains('DeliveryPricing.fromConfigRows'));
      expect(orders, contains('pricing.feeForSellerSubtotals'));
    });
  });
}
