// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for cart item.

import 'product.dart';

class CartItem {
  final String? id;
  final Product product;
  int quantity;
  final String? variantId;
  final String? variantName;
  final double? variantPrice;

  CartItem({
    this.id,
    required this.product,
    this.quantity = 1,
    this.variantId,
    this.variantName,
    this.variantPrice,
  });

  String get cartKey =>
      variantId != null ? '${product.id}:$variantId' : product.id;

  double get unitPrice => variantPrice ?? product.price;

  double get totalPrice => unitPrice * quantity;
}
