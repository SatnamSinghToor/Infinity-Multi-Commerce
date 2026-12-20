// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Automated tests for models test.

import 'package:flutter_test/flutter_test.dart';

import 'package:infinity/models/product.dart';

Map<String, dynamic> _row({
  String? imageUrl,
  List<dynamic>? imageUrls,
  num price = 100,
  num? discountPrice,
  int stock = 5,
}) => {
  'id': 'p-1',
  'name': 'Diya',
  'price': price,
  'discount_price': discountPrice,
  'image_url': imageUrl,
  'image_urls': imageUrls,
  'stock': stock,
  'categories': {'name': 'Grocery Essentials'},
};

void main() {
  group('Product photos', () {
    test('uses image_urls in order, main photo first', () {
      final p = Product.fromSupabaseRow(
        _row(imageUrl: 'a', imageUrls: ['a', 'b', 'c']),
      );
      expect(p.gallery, ['a', 'b', 'c']);
    });

    test('falls back to the single image_url', () {
      final p = Product.fromSupabaseRow(_row(imageUrl: 'a'));
      expect(p.gallery, ['a']);
    });

    test('has no gallery without any photo, and skips empty entries', () {
      expect(Product.fromSupabaseRow(_row()).gallery, isEmpty);
      final p = Product.fromSupabaseRow(
        _row(imageUrl: 'a', imageUrls: ['', 'a', 5]),
      );
      expect(p.gallery, ['a']);
    });
  });

  group('Product prices and stock', () {
    test('the discount price is the selling price', () {
      final p = Product.fromSupabaseRow(_row(price: 200, discountPrice: 150));
      expect(p.price, 150);
      expect(p.originalPrice, 200);
      expect(p.discountPercent, 25);
    });

    test('no discount means no percent off', () {
      final p = Product.fromSupabaseRow(_row(price: 80));
      expect(p.price, 80);
      expect(p.discountPercent, 0);
    });

    test('an empty stock is not available', () {
      expect(Product.fromSupabaseRow(_row(stock: 0)).isAvailable, isFalse);
      expect(Product.fromSupabaseRow(_row(stock: 3)).isAvailable, isTrue);
    });
  });
}
