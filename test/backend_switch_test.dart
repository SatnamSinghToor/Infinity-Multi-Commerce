// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-21T08:40:00Z | Description: Automated tests for backend switch test.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  test('the catalogue switches backend with a dart-define, not a code edit', () {
    final config = read('lib/services/backend/backend_config.dart');
    expect(config, contains("String.fromEnvironment("));
    expect(config, contains("'BACKEND'"));
    expect(config, contains("'supabase'"));

    final provider = read('lib/providers/product_provider.dart');
    // Every read path asks the switch before choosing.
    expect(provider, contains('if (BackendConfig.useFirestore) {'));
    expect(provider, contains('_firestoreBrowse('));
    expect(provider, contains('_firestoreSearch('));
    expect(provider, contains('_catalogue.categoryRows()'));
  });

  test('the default build stays on Supabase until the port is finished', () {
    final provider = read('lib/providers/product_provider.dart');
    // Both RPCs survive: removing them now would break every unported screen.
    expect(provider, contains("rpc(\n      'browse_products'"));
    expect(provider, contains("rpc(\n      'search_products'"));
    // The Postgres realtime channel must not open in Firestore mode.
    expect(
      provider.indexOf('if (BackendConfig.useFirestore) return;'),
      lessThan(provider.indexOf(".channel('products-inventory')")),
    );
  });

  test('Firebase is initialised before the Firestore backend is used', () {
    final main = read('lib/main.dart');
    expect(main, contains('Firebase.initializeApp()'));
    expect(
      main.indexOf('Firebase.initializeApp()'),
      lessThan(main.indexOf('runApp(const MyApp())')),
    );
    expect(read('pubspec.yaml'), contains('cloud_firestore:'));
  });

  test('Firestore rows keep the shape the provider already maps', () {
    final row = read('lib/services/backend/catalogue_row.dart');
    for (final key in [
      "'original_price'",
      "'image_url'",
      "'about_highlights'",
      "'category_name'",
      "'store_name'",
    ]) {
      expect(row, contains(key));
    }
    // No Firebase import here: the mapping must stay unit-testable.
    expect(row, isNot(contains('cloud_firestore')));
  });
}
