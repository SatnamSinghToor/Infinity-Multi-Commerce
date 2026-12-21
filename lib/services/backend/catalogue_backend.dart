// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-21T08:40:00Z | Description: Catalogue read contract shared by Supabase and Firestore.

/// One page of catalogue rows.
///
/// Rows are already shaped like the rows `browse_products` / `search_products`
/// returned, so `ProductProvider` can map them with the code it already has.
class CataloguePage {
  const CataloguePage(this.rows, this.total);

  final List<Map<String, dynamic>> rows;
  final int total;
}

/// The read side of the catalogue. Supabase answers it with an RPC today,
/// Firestore answers it with queries + a count aggregation.
abstract class CatalogueBackend {
  /// Active categories as `{id, name, parent_id, sort_order, image_url, icon_url}`.
  Future<List<Map<String, dynamic>>> categoryRows();

  /// One page of the browse listing.
  ///
  /// [categoryIds] already includes the subcategories when the caller wants
  /// them — resolving the tree is the provider's job, not the backend's.
  Future<CataloguePage> browse({
    List<String>? categoryIds,
    String? sellerId,
    String sort,
    int page,
    int pageSize,
    bool offersOnly,
    bool inStockOnly,
  });

  /// One page of search results.
  Future<CataloguePage> search(
    String query, {
    List<String>? categoryIds,
    String sort,
    int page,
    int pageSize,
    bool offersOnly,
    bool inStockOnly,
  });
}
