// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for product.

import 'package:flutter/foundation.dart';

import '../utils/format.dart';
import 'product_variant.dart';

class Product {
  final String id;
  final String name;
  final String description;
  final double price;
  final double originalPrice;
  final String category;
  final double rating;
  final bool isVeg;
  final bool isAvailable;
  final String unit;
  final int discount;
  final String imageGradient;
  final String? imageUrl;

  final List<String> imageUrls;
  final String sellerId;
  final int stock;

  final String? brand;

  final String? storeName;

  final List<String> highlights;

  final List<ProductVariant> variants;

  const Product({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.originalPrice,
    required this.category,
    this.rating = 0,
    this.isVeg = true,
    this.isAvailable = true,
    this.unit = '1 pc',
    this.discount = 0,
    this.imageGradient = 'green',
    this.imageUrl,
    this.imageUrls = const [],
    this.sellerId = '',
    this.stock = 999,
    this.brand,
    this.storeName,
    this.highlights = const [],
    this.variants = const [],
  });

  static final _foodCategory = RegExp(
    r'fruit|veg|grocery|snack|drink|dairy|bakery|milk|sweet|food|'
    r'beverage|atta|rice|dal|oil|masala|egg|meat|fish|grain|pulse|flour|'
    r'cooking|biscuit|chocolate|juice|tea|coffee|spread|dessert|ready|'
    r'frozen|cut|sprout|produce|organic',
  );

  bool get isFood => _foodCategory.hasMatch(category.toLowerCase());

  bool get hasCompanyBrand => brand != null && brand!.trim().isNotEmpty;

  String? get displayBrand {
    if (hasCompanyBrand) return brand!.trim();
    final store = storeName?.trim();
    return (store == null || store.isEmpty) ? null : store;
  }

  List<String> get gallery {
    if (imageUrls.isNotEmpty) return imageUrls;
    final url = imageUrl;
    return (url == null || url.isEmpty) ? const [] : [url];
  }

  bool get hasVariants => variants.isNotEmpty;

  int get variantCount => variants.length;

  ProductVariant? getVariant(String variantId) {
    try {
      return variants.firstWhere((v) => v.id == variantId);
    } catch (_) {
      return null;
    }
  }

  ProductVariant? get firstAvailableVariant {
    final available = variants.where((v) => v.isAvailable).toList();
    return available.isNotEmpty
        ? available.first
        : (variants.isNotEmpty ? variants.first : null);
  }

  Product withStoreName(String? store) {
    return Product(
      id: id,
      name: name,
      description: description,
      price: price,
      originalPrice: originalPrice,
      category: category,
      rating: rating,
      isVeg: isVeg,
      isAvailable: isAvailable,
      unit: unit,
      discount: discount,
      imageGradient: imageGradient,
      imageUrl: imageUrl,
      imageUrls: imageUrls,
      sellerId: sellerId,
      stock: stock,
      brand: brand,
      storeName: store,
      highlights: highlights,
      variants: variants,
    );
  }

  static const _gradientKeys = [
    'red',
    'orange',
    'yellow',
    'brown',
    'white',
    'green',
  ];

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  factory Product.fromSupabaseRow(Map<String, dynamic> row) {
    final id = row['id'] as String;
    final sellPrice =
        _toDouble(row['discount_price']) ?? _toDouble(row['price']) ?? 0;
    final basePrice = _toDouble(row['price']) ?? sellPrice;
    final categoryMap = row['categories'] as Map<String, dynamic>?;
    final categoryName = categoryMap?['name'] as String? ?? 'Grocery';
    final stock = (row['stock'] as num?)?.toInt() ?? 999;

    final List<ProductVariant> variants = [];
    final variantsData = row['product_variants'] as List?;
    if (variantsData != null) {
      for (final v in variantsData) {
        if (v is Map<String, dynamic>) {
          try {
            variants.add(ProductVariant.fromMap(v));
          } catch (e) {
            debugPrint('Invalid product variant ignored: $e');
          }
        }
      }
    }

    return Product(
      id: id,
      name: row['name'] as String? ?? '',
      description: row['description'] as String? ?? '',
      price: sellPrice,
      originalPrice: basePrice > sellPrice ? basePrice : sellPrice,
      category: categoryName,
      rating: _toDouble(row['rating']) ?? 0,
      isVeg: row['is_veg'] as bool? ?? true,
      isAvailable: stock > 0,
      unit: row['unit'] as String? ?? '1 pc',
      imageUrl: (row['image_url'] as String?)?.trim().isEmpty == true
          ? null
          : (row['image_url'] as String?)?.trim(),
      imageUrls: [
        for (final u in (row['image_urls'] as List?) ?? const [])
          if (u is String && u.trim().isNotEmpty) u.trim(),
      ],
      imageGradient: _gradientKeys[id.hashCode.abs() % _gradientKeys.length],
      sellerId: row['seller_id'] as String? ?? '',
      stock: stock,
      brand: (row['brand'] as String?)?.trim().isNotEmpty == true
          ? row['brand'] as String
          : null,

      highlights: [
        for (final h in (row['about_highlights'] as List?) ?? const [])
          if (h is String && h.trim().isNotEmpty) h.trim(),
      ],
      variants: variants,
    );
  }

  double get discountPrice => price;

  String get formattedPrice => formatRupees(price);

  String get formattedOriginalPrice => formatRupees(originalPrice);

  int get discountPercent {
    if (originalPrice > 0) {
      return ((originalPrice - price) / originalPrice * 100).round();
    }
    return discount;
  }

  bool canAddMore({String? variantId}) {
    if (variantId != null) {
      final variant = getVariant(variantId);
      if (variant != null) {
        return variant.stock > 0;
      }
    }
    return stock > 0;
  }
}
