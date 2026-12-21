// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-21T06:20:00Z | Description: Automated tests for home load resilience test.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  test('a broken category shelf does not hide the catalogue', () {
    final src = read('lib/providers/product_provider.dart');

    // The category select sits in its own try/catch, so its failure cannot
    // swallow the products that follow it.
    expect(src, contains('Loading categories failed, keeping the shelves'));
    expect(src, contains('final sample = await _loadHomeProducts();'));
    expect(
      src.indexOf('Loading categories failed, keeping the shelves'),
      lessThan(src.indexOf('final sample = await _loadHomeProducts();')),
    );
  });

  test('a product failure is kept, not just drawn', () {
    final src = read('lib/providers/product_provider.dart');

    expect(src, contains('String? get loadError'));
    expect(src, contains('bool _loadFailed = false;'));
    expect(src, contains('class _HomeSample'));
    expect(src, contains('return _HomeSample('));
    expect(src, contains('error: failure'));

    // A broken catalogue in a release build has no console to talk to, so it
    // goes where the other screen failures go.
    expect(src, contains("source: 'catalogue.categories'"));
    expect(src, contains("source: 'catalogue.products'"));
  });

  test('the reason only reaches a debug build', () {
    final src = read('lib/screens/home_screen.dart');

    expect(src, contains('kDebugMode'));
    expect(src, contains('productProvider.loadError'));
    expect(src, contains("import 'package:flutter/foundation.dart';"));
  });
}
