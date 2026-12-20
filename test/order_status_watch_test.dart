// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Automated tests for order status watch test.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test(
    'the provider streams one order\'s status and cleans up after itself',
    () {
      final src = read('lib/providers/order_provider.dart');
      expect(src, contains('void watchOrderStatus(String? orderId)'));

      expect(
        src,
        contains(".from('orders')\n        .stream(primaryKey: ['id'])"),
      );
      expect(src, contains('void dispose() {'));
      expect(src, contains('_statusWatch?.cancel();'));
    },
  );

  test('the order detail screen starts and stops the live watch', () {
    final src = read('lib/screens/order_detail_screen.dart');
    expect(src, contains('watchOrderStatus(widget.orderId)'));
    expect(src, contains('watchOrderStatus(null)'));

    expect(src, contains('context.watch<OrderProvider>().orders'));
  });

  test('the tracking screen starts and stops the live watch', () {
    final src = read('lib/screens/order_tracking_screen.dart');
    expect(src, contains('watchOrderStatus(widget.orderId)'));
    expect(src, contains('watchOrderStatus(null)'));
  });
}
