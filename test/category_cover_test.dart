// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T19:45:00Z | Description: Automated tests for category cover test.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  Iterable<File> dartFiles() =>
      Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));

  test('no shelf is covered by a product photo', () {
    // A category tile stands for the shelf, so the first product inside it is
    // never a stand-in cover. That helper is gone; nothing may bring it back.
    for (final file in dartFiles()) {
      expect(
        file.readAsStringSync(),
        isNot(contains('categoryImageUrl')),
        reason: '${file.path} still borrows a product photo for a category',
      );
    }
  });

  test('a category cover comes from the category row', () {
    final provider = read('lib/providers/product_provider.dart');

    // image_url when the category has one, otherwise the tile art from
    // icon_url — and nothing from the product table.
    expect(provider, contains('return url ?? _cardImages[name];'));
    expect(provider, contains('String? categoryPicture(String name)'));
    expect(provider, contains('_categoryImages[name]'));
  });

  test('the screens ask the provider for the cover', () {
    expect(
      read('lib/screens/categories_screen.dart'),
      contains('provider.categoryPicture(name)'),
    );
    expect(
      read('lib/screens/categories_screen.dart'),
      contains('provider.categoryCardImage(name)'),
    );
    expect(
      read('lib/screens/category_listing_screen.dart'),
      contains('provider.categoryImage(name)'),
    );
    expect(
      read('lib/widgets/home_all_sections.dart'),
      contains('provider.categoryImage(subs[i].name)'),
    );
    expect(
      read('lib/widgets/chip_store_sections.dart'),
      contains('provider.categoryImage(name)'),
    );
  });
}
