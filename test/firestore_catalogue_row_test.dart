// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-21T08:40:00Z | Description: Automated tests for the Firestore catalogue row mapping.

import 'package:flutter_test/flutter_test.dart';

import 'package:infinity/services/backend/catalogue_row.dart';

void main() {
  group('productRowFromFirestore', () {
    test('keeps mrp as original_price so the card can strike it', () {
      final row = productRowFromFirestore('p1', <String, dynamic>{
        'name': 'Shimla Apple 1kg',
        'price': 180,
        'mrp': 200,
        'stock': 12,
        'discountPercent': 10,
        'isVeg': true,
        'categoryId': 'c1',
        'categoryName': 'Apples',
        'storeName': 'Sharma Store',
        'imageUrl': 'https://x/1.jpg',
        'imageUrls': <String>['https://x/1.jpg', 'https://x/2.jpg'],
      });

      expect(row['id'], 'p1');
      expect(row['price'], 180);
      expect(row['original_price'], 200);
      expect(row['discount_percent'], 10);
      expect(row['stock'], 12);
      expect(row['is_veg'], true);
      expect(row['category_id'], 'c1');
      expect(row['category_name'], 'Apples');
      expect(row['store_name'], 'Sharma Store');
      expect(row['image_urls'], hasLength(2));
    });

    test('falls back to the selling price when mrp is missing', () {
      final row = productRowFromFirestore('p2', <String, dynamic>{
        'name': 'Bread',
        'price': 40,
      });

      expect(row['original_price'], 40);
      expect(row['stock'], 0);
      expect(row['rating'], 0);
      expect(row['discount_percent'], 0);
      expect(row['is_veg'], false);
    });

    test('survives numbers that arrived as strings from the CSV import', () {
      final row = productRowFromFirestore('p3', <String, dynamic>{
        'name': 'Milk',
        'price': '55.50',
        'mrp': '60',
        'stock': '3',
        'rating': '4.4',
      });

      expect(row['price'], 55.5);
      expect(row['original_price'], 60);
      expect(row['stock'], 3);
      expect(row['rating'], 4.4);
    });

    test('reads the snake_case document the live import wrote', () {
      final row = productRowFromFirestore('p4', <String, dynamic>{
        'name': 'Dr Trust USA Blood Glucose Meter',
        'price': 1299,
        'mrp': 1299,
        'discount_price': 899,
        'stock': 100,
        'rating': null,
        'is_veg': null,
        'is_active': true,
        'category_id': 'c9',
        'seller_id': 's1',
        'image_url': 'https://x/glucose.webp',
        'image_urls': <String>['https://x/glucose.webp'],
      });

      expect(row['price'], 899);
      expect(row['original_price'], 1299);
      expect(row['discount_percent'], 31);
      expect(row['image_url'], 'https://x/glucose.webp');
      expect(row['category_id'], 'c9');
      expect(row['seller_id'], 's1');
      expect(row['stock'], 100);
      expect(row['rating'], 0);
      expect(row['is_veg'], false);
    });
  });

  group('categoryRowFromFirestore', () {
    test('maps the fields the shelves read', () {
      final row = categoryRowFromFirestore('c1', <String, dynamic>{
        'name': 'Fruits',
        'parentId': null,
        'sortOrder': 2,
        'imageUrl': 'https://x/fruits.jpg',
        'iconUrl': 'https://x/fruits-icon.png',
      });

      expect(row['id'], 'c1');
      expect(row['name'], 'Fruits');
      expect(row['parent_id'], isNull);
      expect(row['sort_order'], 2);
      expect(row['image_url'], 'https://x/fruits.jpg');
      expect(row['icon_url'], 'https://x/fruits-icon.png');
    });
  });
}
