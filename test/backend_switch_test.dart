// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-21T08:40:00Z | Description: Automated tests for backend switch test.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  test('the catalogue switches backend with a dart-define', () {
    final config = read('lib/services/backend/backend_config.dart');
    expect(config, contains('String.fromEnvironment('));
    expect(config, contains("'BACKEND'"));
    expect(config, contains("'supabase'"));

    final provider = read('lib/providers/product_provider.dart');
    expect(provider, contains('if (BackendConfig.useFirestore) {'));
    expect(provider, contains('_firestoreBrowse('));
    expect(provider, contains('_firestoreSearch('));
    expect(provider, contains('_catalogue.categoryRows()'));
  });

  test('the default build stays on Supabase', () {
    final provider = read('lib/providers/product_provider.dart');
    expect(provider, contains("'browse_products'"));
    expect(provider, contains("'search_products'"));

    // The Postgres realtime channel must not open in Firestore mode.
    final guard = provider.indexOf('if (BackendConfig.useFirestore) return;');
    final channel = provider.indexOf('products-inventory');
    expect(guard, greaterThan(-1));
    expect(guard, lessThan(channel));
  });

  test('Firebase is initialised before Firestore is used', () {
    final main = read('lib/main.dart');
    final init = main.indexOf('Firebase.initializeApp()');
    expect(init, greaterThan(-1));
    expect(init, lessThan(main.indexOf('runApp(')));
    expect(read('pubspec.yaml'), contains('cloud_firestore:'));
  });

  test('Firestore rows keep the shape the provider maps', () {
    final row = read('lib/services/backend/catalogue_row.dart');
    expect(row, contains("'original_price'"));
    expect(row, contains("'image_url'"));
    expect(row, contains("'about_highlights'"));
    expect(row, contains("'category_name'"));
    expect(row, contains("'store_name'"));
    // No Firebase import here: the mapping stays unit-testable.
    expect(row, isNot(contains('cloud_firestore')));
  });
}
