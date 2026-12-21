// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-21T08:40:00Z | Description: Firestore implementation of the catalogue read path.

import 'package:cloud_firestore/cloud_firestore.dart';

import 'catalogue_backend.dart';
import 'catalogue_row.dart';

/// Reads the catalogue out of Firestore.
///
/// Three differences from the Postgres version matter, and are deliberate:
///
/// * **No offset paging.** Firestore has no cheap `OFFSET`, so a page is read as
///   `limit(page * pageSize)` and the first `(page-1) * pageSize` rows are
///   dropped. It costs more reads on deep pages, which the UI's "load more" is
///   tuned for (`pageSize` 24).
/// * **One array filter per query.** `offersOnly` and `inStockOnly` are applied
///   to the page in Dart instead of adding a `where`, which would need a
///   composite index per filter/order combination.
/// * **Search is prefix or token, not substring.** Firestore cannot do `LIKE
///   '%x%'`. Until Typesense is wired (phase 5) search matches a name prefix
///   first, then falls back to a token match.
class FirestoreCatalogue implements CatalogueBackend {
  FirestoreCatalogue({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  static final FirestoreCatalogue instance = FirestoreCatalogue();

  final FirebaseFirestore _db;

  /// Firestore allows at most 30 values in one `whereIn`.
  static const int _whereInLimit = 30;

  CollectionReference<Map<String, dynamic>> get _products =>
      _db.collection('products');

  @override
  Future<List<Map<String, dynamic>>> categoryRows() async {
    final query = _db
        .collection('categories')
        .where('isActive', isEqualTo: true);
    final snapshot = await query.get();
    final rows = <Map<String, dynamic>>[];
    for (final doc in snapshot.docs) {
      rows.add(categoryRowFromFirestore(doc.id, doc.data()));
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
    final filtered = _applyFilters(
      _products.where('isActive', isEqualTo: true),
      categoryIds: categoryIds,
      sellerId: sellerId,
    );
    final ordered = filtered.orderBy(
      _sortField(sort),
      descending: _sortDescending(sort),
    );
    final skip = (page - 1) * pageSize;
    final snapshot = await ordered.limit(skip + pageSize).get();
    final rows = <Map<String, dynamic>>[];
    for (final doc in snapshot.docs.skip(skip)) {
      rows.add(productRowFromFirestore(doc.id, doc.data()));
    }
    final filtered = _applyRowFilters(rows, offersOnly, inStockOnly);
    return CataloguePage(filtered, await _count(ordered, filtered.length));
  }

  @override
  Future<CataloguePage> search(
    String query, {
    List<String>? categoryIds,
    String sort = 'relevance',
    int page = 1,
    int pageSize = 24,
    bool offersOnly = false,
    bool inStockOnly = false,
  }) async {
    final clean = query.trim().toLowerCase();
    if (clean.isEmpty) return const CataloguePage(<Map<String, dynamic>>[], 0);

    QuerySnapshot<Map<String, dynamic>> snapshot = await _products
        .where('isActive', isEqualTo: true)
        .where('nameLower', isGreaterThanOrEqualTo: clean)
        .where('nameLower', isLessThan: '$clean\uf8ff')
        .orderBy('nameLower')
        .limit(page * pageSize)
        .get();

    if (snapshot.docs.isEmpty) {
      // Nothing starts with the query: fall back to the first word as a token,
      // which is what the export pre-computed for this purpose.
      final word = clean.split(RegExp(r'\s+')).first;
      snapshot = await _products
          .where('isActive', isEqualTo: true)
          .where('tokens', arrayContains: word)
          .limit(page * pageSize)
          .get();
    }

    final rows = <Map<String, dynamic>>[];
    for (final doc in snapshot.docs) {
      rows.add(productRowFromFirestore(doc.id, doc.data()));
    }
    // Category and the two "only" switches are cheap to apply here and would
    // otherwise need an index per combination.
    final scoped = _filterByCategory(rows, categoryIds);
    final filtered = _applyRowFilters(scoped, offersOnly, inStockOnly);
    filtered.sort((a, b) => '${a['name']}'.compareTo('${b['name']}'));
    final skip = (page - 1) * pageSize;
    final pageRows = filtered.skip(skip).take(pageSize).toList();
    return CataloguePage(pageRows, filtered.length);
  }

  Query<Map<String, dynamic>> _applyFilters(
    Query<Map<String, dynamic>> query, {
    List<String>? categoryIds,
    String? sellerId,
  }) {
    var result = query;
    if (categoryIds != null && categoryIds.isNotEmpty) {
      result = result.where(
        'categoryId',
        whereIn: categoryIds.take(_whereInLimit).toList(),
      );
    }
    final cleanSeller = sellerId?.trim() ?? '';
    if (cleanSeller.isNotEmpty) {
      result = result.where('sellerId', isEqualTo: cleanSeller);
    }
    return result;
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

  Future<int> _count(Query<Map<String, dynamic>> query, int fallback) async {
    try {
      final snapshot = await query.count().get();
      return snapshot.count ?? fallback;
    } catch (_) {
      // Aggregation is a paid-tier nicety in some SDK versions; a page without
      // a total still renders, it just stops saying "x of y".
      return fallback;
    }
  }

  String _sortField(String sort) {
    switch (sort) {
      case 'price_low':
      case 'price_high':
        return 'price';
      case 'rating':
        return 'rating';
      case 'discount':
        return 'discountPercent';
      case 'popular':
        // There is no `popularity` field in the export yet; rating is the
        // closest field that every document actually has. A missing field in
        // `orderBy` would silently empty the whole listing.
        return 'rating';
      case 'newest':
      case 'relevance':
      default:
        return 'createdAt';
    }
  }

  bool _sortDescending(String sort) => sort != 'price_low';
}
