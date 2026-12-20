// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for order.

import 'cart_item.dart';
import 'product.dart';

class Order {
  final String id;
  final List<CartItem> items;
  final double totalAmount;
  final String address;
  final String phone;
  final String name;
  final DateTime dateTime;
  final String status;
  final String? deliveryId;

  final double deliveryFee;

  final double walletUsed;

  final double tip;

  Order({
    required this.id,
    required this.items,
    required this.totalAmount,
    required this.address,
    required this.phone,
    required this.name,
    required this.dateTime,
    this.status = 'pending',
    this.deliveryId,
    this.deliveryFee = 0,
    this.walletUsed = 0,
    this.tip = 0,
  });

  static const selectColumns =
      'id, status, total_amount, delivery_address, created_at, delivery_id, '
      'delivery_fee, wallet_used, tip, order_items(quantity, price_at_purchase, '
      'products(id, name, description, price, discount_price, image_url, '
      'unit, rating, is_veg, stock, seller_id, categories(name)))';

  factory Order.fromSupabaseRow(Map<String, dynamic> row) {
    final itemRows = (row['order_items'] as List?) ?? const [];
    final items = <CartItem>[];
    for (final raw in itemRows) {
      if (raw is! Map) continue;
      final productRow = raw['products'] as Map<String, dynamic>?;
      if (productRow == null) continue;
      items.add(
        CartItem(
          product: Product.fromSupabaseRow(productRow),
          quantity: (raw['quantity'] as num?)?.toInt() ?? 1,
        ),
      );
    }

    return Order(
      id: row['id'] as String,
      items: items,
      totalAmount: (row['total_amount'] as num?)?.toDouble() ?? 0,
      address: row['delivery_address'] as String? ?? '',

      phone: '',
      name: '',
      dateTime:
          DateTime.tryParse(row['created_at'] as String? ?? '') ??
          DateTime.now(),
      status: row['status'] as String? ?? 'pending',
      deliveryId: row['delivery_id'] as String?,
      deliveryFee: (row['delivery_fee'] as num?)?.toDouble() ?? 0,
      walletUsed: (row['wallet_used'] as num?)?.toDouble() ?? 0,
      tip: (row['tip'] as num?)?.toDouble() ?? 0,
    );
  }

  String get formattedDate {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final h12 = dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
    final ap = dateTime.hour < 12 ? 'AM' : 'PM';
    return '${dateTime.day} ${months[dateTime.month - 1]} ${dateTime.year}, '
        '$h12:${dateTime.minute.toString().padLeft(2, '0')} $ap';
  }

  String get shortRef =>
      '#${(id.length > 8 ? id.substring(0, 8) : id).toUpperCase()}';

  String get statusLabel {
    return status
        .split('_')
        .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  double get itemsSubtotal =>
      items.fold(0.0, (sum, item) => sum + item.totalPrice);

  static int stepIndexFor(String status) {
    switch (status.toLowerCase()) {
      case 'cancelled':
        return -1;
      case 'confirmed':
        return 0;
      case 'preparing':
      case 'ready_for_pickup':
        return 1;
      case 'out_for_delivery':
        return 2;
      case 'delivered':
        return 3;
      default:
        return 0;
    }
  }

  int get stepIndex => stepIndexFor(status);
}
