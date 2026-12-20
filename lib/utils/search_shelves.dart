// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T00:00:00Z | Description: Groups flat search results into shoppable shelves.

import '../models/product.dart';

/// One horizontal shelf on the search results page.
///
/// A shelf is either a brand the shopper searched for ("Kurkure") or a
/// category the matches belong to ("Hair", "Dairy, Bread & Eggs").
class SearchShelfGroup {
  final String key;
  final String title;
  final List<Product> products;
  final String? categoryName;
  final String? categoryId;
  final String? brand;

  const SearchShelfGroup({
    required this.key,
    required this.title,
    required this.products,
    this.categoryName,
    this.categoryId,
    this.brand,
  });

  bool get isBrandShelf => brand != null && brand!.isNotEmpty;
}

class _GroupBuilder {
  final String key;
  final String? categoryName;
  final String? categoryId;
  final String? brand;
  final List<Product> products = [];

  _GroupBuilder({
    required this.key,
    this.categoryName,
    this.categoryId,
    this.brand,
  });
}

/// Splits [products] into shelves while keeping the server's relevance order.
///
/// - Duplicate rows (the fuzzy search pass can repeat exact hits) are dropped.
/// - A product joins a brand shelf when its brand matches the query, so a
///   search for "kurkure" heads its shelf "Kurkure" instead of "Chips &
///   Namkeen".
/// - Otherwise products group by their category.
/// - When only one category shelf exists, the shopper's own query becomes the
///   heading ("Shampoo" instead of the wider category "Hair").
List<SearchShelfGroup> groupSearchShelves({
  required List<Product> products,
  required String query,
  Map<String, String> categoryIds = const {},
}) {
  final unique = <Product>[];
  final seenIds = <String>{};
  for (final product in products) {
    if (seenIds.add(product.id)) unique.add(product);
  }
  if (unique.isEmpty) return const [];

  final tokens = _queryTokens(query);
  final builders = <String, _GroupBuilder>{};

  for (final product in unique) {
    final brand = product.brand?.trim() ?? '';
    final category = product.category.trim();
    final brandMatches = brand.isNotEmpty && _matchesQuery(brand, tokens);
    final key = brandMatches
        ? 'brand:${brand.toLowerCase()}'
        : 'category:${category.toLowerCase()}';
    final builder = builders.putIfAbsent(
      key,
      () => _GroupBuilder(
        key: key,
        categoryName: category.isEmpty ? null : category,
        categoryId: category.isEmpty ? null : categoryIds[category],
        brand: brandMatches ? brand : null,
      ),
    );
    builder.products.add(product);
  }

  final entries = builders.values.toList();
  final queryTitle = _titleCase(tokens.join(' '));
  final usedTitles = <String>{
    for (final entry in entries)
      if (entry.brand != null) entry.brand!.trim().toLowerCase(),
  };
  final categoryEntries = entries
      .where((entry) => entry.brand == null)
      .toList();

  final titles = <String, String>{};
  for (final entry in entries) {
    if (entry.brand != null) {
      titles[entry.key] = entry.brand!;
      continue;
    }

    var title = entry.categoryName ?? 'Products';
    if (entries.length == 1) {
      if (queryTitle.isNotEmpty) title = queryTitle;
    } else if (!_containsAnyToken(title, tokens)) {
      final candidate = _bestMatchingTokenTitle(entry.products, tokens);
      if (candidate != null) {
        final lower = candidate.toLowerCase();
        final clashesWithCategory = categoryEntries.any(
          (other) =>
              other.key != entry.key &&
              _containsToken(other.categoryName ?? '', lower),
        );
        if (!clashesWithCategory && usedTitles.add(lower)) {
          title = candidate;
        }
      }
    }
    titles[entry.key] = title;
  }

  return [
    for (final entry in entries)
      SearchShelfGroup(
        key: entry.key,
        title: titles[entry.key]!,
        products: List.unmodifiable(entry.products),
        categoryName: entry.categoryName,
        categoryId: entry.categoryId,
        brand: entry.brand,
      ),
  ];
}

List<String> _queryTokens(String query) => query
    .toLowerCase()
    .split(RegExp(r'[^a-z0-9]+'))
    .where((token) => token.length >= 2)
    .toList();

String _titleCase(String input) => input
    .trim()
    .split(RegExp(r'\s+'))
    .where((word) => word.isNotEmpty)
    .map((word) {
      if (word == word.toLowerCase()) {
        return word[0].toUpperCase() + word.substring(1);
      }
      return word;
    })
    .join(' ');

bool _containsToken(String value, String token) {
  final lower = value.toLowerCase();
  if (token.length < 3) return false;
  final words = lower.split(RegExp(r'[^a-z0-9]+'));
  return words.any((word) => word.isNotEmpty && (word == token));
}

bool _containsAnyToken(String value, List<String> tokens) =>
    tokens.any((token) => _containsToken(value, token));

bool _matchesQuery(String value, List<String> tokens) {
  final lower = value.toLowerCase();
  final words = lower
      .split(RegExp(r'[^a-z0-9]+'))
      .where((word) => word.isNotEmpty)
      .toList();
  final joined = words.join();
  for (final token in tokens) {
    if (token.length < 3) continue;
    if (joined == token) return true;
    for (final word in words) {
      if (word == token) return true;
      if (token.length >= 4 && word.startsWith(token)) return true;
      if (word.length >= 4 && token.startsWith(word)) return true;
    }
  }
  return false;
}

String? _bestMatchingTokenTitle(List<Product> products, List<String> tokens) {
  for (final token in tokens) {
    if (token.length < 4) continue;
    var hits = 0;
    for (final product in products) {
      if (product.name.toLowerCase().contains(token)) hits += 1;
    }
    if (hits > 0 && hits * 2 >= products.length) {
      return _titleCase(token);
    }
  }
  return null;
}
