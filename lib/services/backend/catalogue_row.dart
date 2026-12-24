// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-21T08:40:00Z | Description: Maps Firestore documents to the row shape the catalogue already uses.

/// Firestore document -> the row shape `browse_products` used to return.
///
/// Kept free of every Firebase import so it can be unit tested without a
/// plugin, and so a later port of the seller screens can reuse it.
///
/// The live catalogue was imported with Postgres column names (`is_active`,
/// `image_url`, `discount_price` ...), while the planned export in
/// `tools/pg_to_firestore.py` uses camelCase (`imageUrl`, `discountPercent`).
/// Both shapes are read here so either import renders.
Map<String, dynamic> productRowFromFirestore(
  String id,
  Map<String, dynamic> data,
) {
  final rawPrice = numberOrNull(data['price']);
  final mrp = numberOrNull(
    _first(data, ['mrp', 'original_price', 'originalPrice']),
  );
  final discountPrice = numberOrNull(
    _first(data, ['discount_price', 'discountPrice']),
  );
  // A `discount_price` below the shelf price is the offer price; `price` and
  // `mrp` are then the struck-through original.
  final hasOffer =
      discountPrice != null &&
      discountPrice > 0 &&
      (rawPrice == null || discountPrice < rawPrice);
  final selling = hasOffer ? discountPrice : (rawPrice ?? mrp);
  num base = selling ?? 0;
  for (final candidate in [mrp, rawPrice]) {
    if (candidate != null && candidate > base) base = candidate;
  }
  final explicitDiscount = numberOrNull(
    _first(data, ['discountPercent', 'discount_percent']),
  );
  final derivedDiscount = base > 0 && selling != null && base > selling
      ? ((base - selling) / base * 100).round()
      : 0;
  final stock = numberOrNull(data['stock']);
  final rating = numberOrNull(data['rating']);
  return <String, dynamic>{
    'id': id,
    'name': data['name'],
    'description': data['description'],
    'price': selling,
    'original_price': base,
    'image_url': _first(data, ['imageUrl', 'image_url']),
    'image_urls': _first(data, ['imageUrls', 'image_urls']),
    'unit': data['unit'],
    'rating': rating ?? 0,
    'is_veg': (data['isVeg'] ?? data['is_veg']) == true,
    'stock': stock?.toInt() ?? 0,
    'seller_id': _first(data, ['sellerId', 'seller_id']),
    'brand': data['brand'],
    'about_highlights': _first(data, ['aboutHighlights', 'about_highlights']),
    'category_id': _first(data, ['categoryId', 'category_id']),
    'category_name': _first(data, ['categoryName', 'category_name']),
    'store_name': _first(data, ['storeName', 'store_name']),
    'discount_percent': explicitDiscount?.toInt() ?? derivedDiscount,
    'created_at': _first(data, ['createdAt', 'created_at']),
  };
}

/// Firestore category document -> the row shape the home shelf expects.
Map<String, dynamic> categoryRowFromFirestore(
  String id,
  Map<String, dynamic> data,
) {
  return <String, dynamic>{
    'id': id,
    'name': data['name'],
    'parent_id': _first(data, ['parentId', 'parent_id']),
    'sort_order':
        numberOrNull(_first(data, ['sortOrder', 'sort_order']))?.toInt() ?? 0,
    'image_url': _first(data, ['imageUrl', 'image_url']),
    'icon_url': _first(data, ['iconUrl', 'icon_url']),
  };
}

/// Firestore happily stores a number where an int is expected (and a string in
/// old imports), so read defensively instead of casting.
num? numberOrNull(Object? value) {
  if (value is num) return value;
  if (value is String) return num.tryParse(value);
  return null;
}

Object? _first(Map<String, dynamic> data, List<String> keys) {
  for (final key in keys) {
    final value = data[key];
    if (value != null) return value;
  }
  return null;
}
