// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Automated tests for delivery run details test.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  test('calling still goes through the phone\'s own dialler', () {
    final src = read('lib/utils/launch_actions.dart');
    expect(src, contains("Uri(scheme: 'tel', path: digits)"));
  });

  test('a run knows its pickup store and the customer to call', () {
    final src = read('lib/screens/delivery/delivery_orders_screen.dart');
    expect(src, contains("from('stores')"));
    expect(src, contains("select('owner_id, name, address, lat, lng')"));
    expect(src, contains("from('profiles')"));
    expect(src, contains("select('id, phone')"));

    expect(src, contains('isMine ? _phoneByCustomer'));
  });

  test('a pickup/contact lookup failure is logged without losing runs', () {
    final src = read('lib/screens/delivery/delivery_orders_screen.dart');
    expect(
      src,
      contains("debugPrint('Run pickup/contact lookup failed: \$e');"),
    );
    expect(src, contains('_available = availableList;'));
    expect(src, contains('_mine = mineList;'));
  });

  test('the run card offers Navigate, and Call once claimed', () {
    final src = read('lib/screens/delivery/delivery_orders_screen.dart');
    expect(src, contains('l10n.deliveryOrdersNavigate'));
    expect(src, contains('l10n.deliveryOrdersCall'));
    expect(src, contains('l10n.deliveryOrdersMoreItems('));
    expect(src, contains('l10n.deliveryOrdersPickFrom'));
    expect(src, contains('l10n.deliveryOrdersDeliverTo'));
    final arb = read('lib/l10n/app_en.arb');
    expect(arb, contains('"deliveryOrdersNavigate"'));
    expect(arb, contains('"deliveryOrdersCall"'));
    expect(arb, contains('"deliveryOrdersPickFrom"'));
    expect(arb, contains('"deliveryOrdersDeliverTo"'));
  });
}
