// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-21T08:40:00Z | Description: Maps Firestore documents to the row shape the catalogue already uses.

/// Firestore document -> the row shape `browse_products` used to return.
///
/// Kept free of every Firebase import so it can be unit tested without a
/// plugin, and so a later port of the seller screens can reuse it.
Map<String, dynamic> productRowFromFirestore(
  String id,
  Map<String, dynamic> data,
) {
  final price = numberOrNull(data['price']);
  final mrp = numberOrNull(data['mrp']);
  final stock = numberOrNull(data['stock']);
  return <String, dynamic>{
    'id': id,
    'name': data['name'],
    'description': data['description'],
    'price': price,
    'original_price': mrp ?? price,
    'image_url': data['imageUrl'],
    'image_urls': data['imageUrls'],
    'unit': data['unit'],
    'rating': numberOrNull(data['rating']) ?? 0,
    'is_veg': data['isVeg'] == true,
    'stock': stock?.toInt() ?? 0,
    'seller_id': data['sellerId'],
    'brand': data['brand'],
    'about_highlights': data['aboutHighlights'],
    'category_id': data['categoryId'],
    'category_name': data['categoryName'],
    'store_name': data['storeName'],
    'discount_percent': numberOrNull(data['discountPercent'])?.toInt() ?? 0,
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
    'parent_id': data['parentId'],
    'sort_order': numberOrNull(data['sortOrder'])?.toInt() ?? 0,
    'image_url': data['imageUrl'],
    'icon_url': data['iconUrl'],
  };
}

/// Firestore happily stores a number where an int is expected (and a string in
/// old imports), so read defensively instead of casting.
num? numberOrNull(Object? value) {
  if (value is num) return value;
  if (value is String) return num.tryParse(value);
  return null;
}
