// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T00:00:00Z | Description: Automated tests for search shelf grouping and unit pricing.

import 'package:flutter_test/flutter_test.dart';

import 'package:infinity/models/product.dart';
import 'package:infinity/utils/search_shelves.dart';
import 'package:infinity/utils/unit_price.dart';

Product _product(
  String id, {
  required String name,
  required String category,
  String? brand,
  List<String> highlights = const [],
}) {
  return Product(
    id: id,
    name: name,
    description: '',
    price: 100,
    originalPrice: 100,
    category: category,
    brand: brand,
    highlights: highlights,
  );
}

void main() {
  group('groupSearchShelves', () {
    test('drops the duplicates the fuzzy search pass repeats', () {
      final products = [
        _product(
          'a',
          name: 'Kurkure Masala Munch',
          category: 'Snacks',
          brand: 'Kurkure',
        ),
        _product(
          'a',
          name: 'Kurkure Masala Munch',
          category: 'Snacks',
          brand: 'Kurkure',
        ),
        _product(
          'b',
          name: 'Kurkure Chilli Chatka',
          category: 'Snacks',
          brand: 'Kurkure',
        ),
      ];
      final groups = groupSearchShelves(products: products, query: 'kurkure');
      expect(groups, hasLength(1));
      expect(groups.first.products.map((p) => p.id), ['a', 'b']);
    });

    test('a brand that matches the query gets its own shelf', () {
      final products = [
        _product(
          'k1',
          name: 'Kurkure Masala Munch',
          category: 'Chips & Namkeen',
          brand: 'Kurkure',
        ),
        _product(
          'k2',
          name: 'Kurkure Chilli Chatka',
          category: 'Chips & Namkeen',
          brand: 'Kurkure',
        ),
      ];
      final groups = groupSearchShelves(
        products: products,
        query: 'kurkure',
        categoryIds: const {'Chips & Namkeen': 'cat-chips'},
      );
      expect(groups, hasLength(1));
      expect(groups.first.title, 'Kurkure');
      expect(groups.first.brand, 'Kurkure');
      expect(groups.first.isBrandShelf, isTrue);
      expect(groups.first.categoryName, 'Chips & Namkeen');
      expect(groups.first.categoryId, 'cat-chips');
    });

    test("brand punctuation still matches: Lay's for lays", () {
      final products = [
        _product(
          'l1',
          name: "Lay's Chips",
          category: 'Chips & Namkeen',
          brand: "Lay's",
        ),
      ];
      final groups = groupSearchShelves(products: products, query: 'lays');
      expect(groups.first.title, "Lay's");
      expect(groups.first.brand, "Lay's");
    });

    test('a single category shelf takes the query as its heading', () {
      final products = [
        _product('s1', name: 'Pilgrim Biotin Shampoo', category: 'Hair'),
        _product('s2', name: 'Clinic Plus Shampoo', category: 'Hair'),
      ];
      final groups = groupSearchShelves(
        products: products,
        query: 'shampoo',
        categoryIds: const {'Hair': 'cat-hair'},
      );
      expect(groups, hasLength(1));
      expect(groups.first.title, 'Shampoo');
      expect(groups.first.categoryName, 'Hair');
      expect(groups.first.categoryId, 'cat-hair');
      expect(groups.first.brand, isNull);
    });

    test(
      'several categories keep relevance order and their category names',
      () {
        final products = [
          _product(
            'm1',
            name: 'Tata Tea Milk Mix',
            category: 'Tea, Coffee & Milk Drinks',
            brand: 'Tata',
          ),
          _product(
            'm2',
            name: 'Amul Milk',
            category: 'Dairy, Bread & Eggs',
            brand: 'Amul',
          ),
          _product(
            'm3',
            name: 'Nescafe Milk Coffee',
            category: 'Tea, Coffee & Milk Drinks',
            brand: 'Nescafe',
          ),
        ];
        final groups = groupSearchShelves(products: products, query: 'milk');
        expect(groups.map((g) => g.title), [
          'Tea, Coffee & Milk Drinks',
          'Dairy, Bread & Eggs',
        ]);
        expect(groups[0].products.map((p) => p.id), ['m1', 'm3']);
        expect(groups[1].products.map((p) => p.id), ['m2']);
      },
    );

    test(
      'matching brands shelf first, other matches stay in their category',
      () {
        final products = [
          _product(
            'l1',
            name: "Lay's Chips",
            category: 'Chips & Namkeen',
            brand: "Lay's",
          ),
          _product('b1', name: 'Bingo Chips', category: 'Chips & Namkeen'),
        ];
        final groups = groupSearchShelves(
          products: products,
          query: 'lays chips',
        );
        expect(groups.map((g) => g.title), ["Lay's", 'Chips & Namkeen']);
        expect(groups[0].brand, "Lay's");
        expect(groups[1].brand, isNull);
      },
    );

    test('works with a comma separated shopping list query', () {
      final products = [
        _product('s1', name: 'Clinic Plus Shampoo', category: 'Hair'),
        _product(
          'k1',
          name: 'Kurkure Masala Munch',
          category: 'Chips & Namkeen',
          brand: 'Kurkure',
        ),
      ];
      final groups = groupSearchShelves(
        products: products,
        query: 'shampoo, kurkure',
      );
      expect(groups.map((g) => g.title), ['Shampoo', 'Kurkure']);
      expect(groups[0].brand, isNull);
      expect(groups[1].brand, 'Kurkure');
    });

    test('an empty result set has no shelves', () {
      expect(groupSearchShelves(products: const [], query: 'shampoo'), isEmpty);
    });
  });

  group('unitPriceLabel', () {
    test('price per 100 ml comes from the pack size', () {
      expect(unitPriceLabel('200 ml', 196), '₹98/100 ml');
      expect(unitPriceLabel('180 ml', 189), '₹105/100 ml');
    });

    test('grams and kilograms both report per 100 g', () {
      expect(unitPriceLabel('100 GM', 17.85), '₹17.85/100 g');
      expect(unitPriceLabel('75 g', 30), '₹40/100 g');
      expect(unitPriceLabel('1 kg', 200), '₹20/100 g');
    });

    test('litres report per 100 ml and keep one decimal when needed', () {
      expect(unitPriceLabel('1 L', 99), '₹9.9/100 ml');
    });

    test('counts and pack sizes without a quantity have no unit price', () {
      expect(unitPriceLabel('pcs', 20), isNull);
      expect(unitPriceLabel('g', 20), isNull);
      expect(unitPriceLabel('2 pcs', 20), isNull);
      expect(unitPriceLabel('200 ml', 0), isNull);
    });
  });
}
