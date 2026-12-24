// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-21T08:40:00Z | Description: Firestore implementation of the catalogue read path.

import 'package:cloud_firestore/cloud_firestore.dart';

import 'catalogue_backend.dart';
import 'catalogue_row.dart';

/// Reads the catalogue out of Firestore.
///
/// The catalogue is small (a few hundred products) and the live collection was
/// imported with Postgres column names (`is_active`, `category_id`, `price`,
/// `discount_price` ...). Filtering and sorting therefore happen in Dart on one
/// cached snapshot instead of inside the query:
///
/// * **No composite indexes needed.** `where(is_active) + whereIn(categoryId)
///   + orderBy(sortField)` needs one index per filter/sort pair, and none of
///   them are deployed on the project, so every such query fails with
///   `FAILED_PRECONDITION: The query requires an index`.
/// * **No offset paging.** A page is a `skip/take` slice of the sorted rows.
/// * **Search is substring, case-insensitive**, with a token fallback.
/// * The snapshot is cached for a short while so the shelves, the tabs and the
///   search box do not re-read the whole collection on every keystroke.
class FirestoreCatalogue implements CatalogueBackend {
  FirestoreCatalogue({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  static final FirestoreCatalogue instance = FirestoreCatalogue();

  final FirebaseFirestore _db;

  static const Duration _cacheTtl = Duration(minutes: 2);

  List<Map<String, dynamic>>? _activeCache;
  DateTime? _activeCacheAt;

  CollectionReference<Map<String, dynamic>> get _products =>
      _db.collection('products');

  @override
  Future<List<Map<String, dynamic>>> categoryRows() async {
    final snapshot = await _db.collection('categories').get();
    final rows = <Map<String, dynamic>>[];
    for (final doc in snapshot.docs) {
      final data = doc.data();
      if (_isActive(data) != true) continue;
      rows.add(categoryRowFromFirestore(doc.id, data));
    }
    // The Supabase query was ordered by name; keep that so the shelf order and
    // the tests that read it do not change with the backend.
    rows.sort((a, b) => '${a['name']}'.compareTo('${b['name']}'));
    return rows;
  }

  @override
  Future<CataloguePage> browse({
    List<String>? categoryIds,
    String? sellerId,
    String sort = 'relevance',
    int page = 1,
    int pageSize = 24,
    bool offersOnly = false,
    bool inStockOnly = false,
  }) async {
    final all = await _activeProductRows();
    var rows = _filterByCategory(all, categoryIds);
    final cleanSeller = sellerId?.trim() ?? '';
    if (cleanSeller.isNotEmpty) {
      rows = [
        for (final row in rows)
          if (row['seller_id'] == cleanSeller) row,
      ];
    }
    rows = _applyRowFilters(rows, offersOnly, inStockOnly);
    final sorted = List<Map<String, dynamic>>.from(rows)..sort(_comparator(sort));
    final skip = (page - 1) * pageSize;
    final pageRows = skip >= sorted.length
        ? const <Map<String, dynamic>>[]
        : sorted.skip(skip).take(pageSize).toList();
    return CataloguePage(pageRows, sorted.length);
  }

  @override
  Future<CataloguePage> search(
    String query, {
    List<String>? categoryIds,
    String? sellerId,
    String sort = 'relevance',
    int page = 1,
    int pageSize = 24,
    bool offersOnly = false,
    bool inStockOnly = false,
  }) async {
    final clean = query.trim().toLowerCase();
    if (clean.isEmpty) return const CataloguePage(<Map<String, dynamic>>[], 0);

    final all = await _activeProductRows();
    var matches = [
      for (final row in all)
        if ('${row['name'] ?? ''}'.toLowerCase().contains(clean)) row,
    ];
    if (matches.isEmpty) {
      // Nothing contains the whole phrase: try every word on its own, which is
      // the token fallback the Postgres search had.
      final words = clean
          .split(RegExp(r'\s+'))
          .where((word) => word.length > 2)
          .toList();
      if (words.isNotEmpty) {
        matches = [
          for (final row in all)
            if (words.any(
              (word) => '${row['name'] ?? ''}'.toLowerCase().contains(word),
            ))
              row,
        ];
      }
    }
    var rows = _filterByCategory(matches, categoryIds);
    final cleanSeller = sellerId?.trim() ?? '';
    if (cleanSeller.isNotEmpty) {
      rows = [
        for (final row in rows)
          if (row['seller_id'] == cleanSeller) row,
      ];
    }
    rows = _applyRowFilters(rows, offersOnly, inStockOnly);
    final sorted = List<Map<String, dynamic>>.from(rows)
      ..sort((a, b) => '${a['name']}'.compareTo('${b['name']}'));
    final skip = (page - 1) * pageSize;
    final pageRows = skip >= sorted.length
        ? const <Map<String, dynamic>>[]
        : sorted.skip(skip).take(pageSize).toList();
    return CataloguePage(pageRows, sorted.length);
  }

  /// Every active product row, read once and cached for [_cacheTtl].
  Future<List<Map<String, dynamic>>> _activeProductRows() async {
    final cached = _activeCache;
    final cachedAt = _activeCacheAt;
    if (cached != null &&
        cachedAt != null &&
        DateTime.now().difference(cachedAt) < _cacheTtl) {
      return cached;
    }
    final snapshot = await _products.get();
    final rows = <Map<String, dynamic>>[];
    for (final doc in snapshot.docs) {
      final data = doc.data();
      if (_isActive(data) == false) continue;
      rows.add(productRowFromFirestore(doc.id, data));
    }
    _activeCache = rows;
    _activeCacheAt = DateTime.now();
    return rows;
  }

  /// `is_active` is the column name in the live import, `isActive` in the
  /// planned export. A document with neither is treated as active.
  static bool? _isActive(Map<String, dynamic> data) {
    final value = data['is_active'] ?? data['isActive'];
    if (value is bool) return value;
    return null;
  }

  List<Map<String, dynamic>> _filterByCategory(
    List<Map<String, dynamic>> rows,
    List<String>? categoryIds,
  ) {
    if (categoryIds == null || categoryIds.isEmpty) return rows;
    final wanted = categoryIds.toSet();
    final kept = <Map<String, dynamic>>[];
    for (final row in rows) {
      if (wanted.contains(row['category_id'])) kept.add(row);
    }
    return kept;
  }

  List<Map<String, dynamic>> _applyRowFilters(
    List<Map<String, dynamic>> rows,
    bool offersOnly,
    bool inStockOnly,
  ) {
    var result = rows;
    if (offersOnly) {
      final offered = <Map<String, dynamic>>[];
      for (final row in result) {
        final percent = (row['discount_percent'] as num?) ?? 0;
        if (percent > 0) offered.add(row);
      }
      result = offered;
    }
    if (inStockOnly) {
      final stocked = <Map<String, dynamic>>[];
      for (final row in result) {
        final stock = (row['stock'] as num?) ?? 0;
        if (stock > 0) stocked.add(row);
      }
      result = stocked;
    }
    return result;
  }

  Comparator<Map<String, dynamic>> _comparator(String sort) {
    double number(Map<String, dynamic> row, String key) {
      final value = row[key];
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value) ?? 0;
      return 0;
    }

    DateTime date(Map<String, dynamic> row) {
      final value = row['created_at'];
      if (value is Timestamp) return value.toDate();
      if (value is DateTime) return value;
      final text = '${value ?? ''}'.replaceFirst(' ', 'T');
      return DateTime.tryParse(text) ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    }

    int byName(Map<String, dynamic> a, Map<String, dynamic> b) =>
        '${a['name'] ?? ''}'.compareTo('${b['name'] ?? ''}');

    switch (sort) {
      case 'price_low':
        return (a, b) {
          final cmp = number(a, 'price').compareTo(number(b, 'price'));
          return cmp != 0 ? cmp : byName(a, b);
        };
      case 'price_high':
        return (a, b) {
          final cmp = number(b, 'price').compareTo(number(a, 'price'));
          return cmp != 0 ? cmp : byName(a, b);
        };
      case 'rating':
      case 'popular':
        return (a, b) {
          final cmp = number(b, 'rating').compareTo(number(a, 'rating'));
          return cmp != 0 ? cmp : byName(a, b);
        };
      case 'discount':
        return (a, b) {
          final cmp = number(
            b,
            'discount_percent',
          ).compareTo(number(a, 'discount_percent'));
          return cmp != 0 ? cmp : byName(a, b);
        };
      case 'newest':
      case 'relevance':
      default:
        return (a, b) {
          final cmp = date(b).compareTo(date(a));
          return cmp != 0 ? cmp : byName(a, b);
        };
    }
  }
}
