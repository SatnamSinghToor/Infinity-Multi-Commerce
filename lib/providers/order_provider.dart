// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for order provider.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase/supabase.dart' show PostgrestException;

import '../models/cart_item.dart';
import '../models/order.dart';
import '../services/supabase_service.dart';
import '../utils/delivery_pricing.dart';

class OrderProvider extends ChangeNotifier {
  final List<Order> _orders = [];
  bool _isLoading = false;

  bool _loadFailed = false;

  static DeliveryPricing pricing = DeliveryPricing.defaults;

  static double get freeDeliveryThreshold => pricing.freeThreshold;
  static double get baseDeliveryFee => pricing.baseFee;

  static Future<void> loadPricing() async {
    try {
      final rows = await SupabaseService.client
          .from('platform_config')
          .select('key, numeric_value, value')
          .inFilter('key', DeliveryPricing.keys)
          .isFilter('store_id', null)
          .or('effective_to.is.null,effective_to.gt.now()');
      pricing = DeliveryPricing.fromConfigRows(
        List<Map<String, dynamic>>.from(rows),
      );
    } catch (e) {
      debugPrint('Delivery pricing read failed, using defaults: $e');
    }
  }

  List<Order> get orders => List.unmodifiable(_orders.reversed);

  List<String> get recentProductIds {
    final sorted = [..._orders]
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
    final seen = <String>{};
    return [
      for (final order in sorted)
        if (order.status != 'cancelled')
          for (final item in order.items)
            if (seen.add(item.product.id)) item.product.id,
    ];
  }

  bool get isLoading => _isLoading;
  bool get loadFailed => _loadFailed;

  String? get _userId => SupabaseService.client.auth.currentUser?.id;

  void resetLocal() {
    _listWatch?.cancel();
    _listWatch = null;
    _orders.clear();
    notifyListeners();
  }

  static double deliveryFeeFor(List<CartItem> cartItems) {
    final bySeller = <String, double>{};
    for (final item in cartItems) {
      bySeller[item.product.sellerId] =
          (bySeller[item.product.sellerId] ?? 0) + item.totalPrice;
    }
    return pricing.feeForSellerSubtotals(bySeller.values);
  }

  Future<void> loadOrders() async {
    final uid = _userId;
    if (uid == null) return;

    _isLoading = true;
    _loadFailed = false;
    notifyListeners();

    try {
      final rows = await SupabaseService.client
          .from('orders')
          .select(Order.selectColumns)
          .eq('customer_id', uid)
          .order('created_at', ascending: false);

      _orders.clear();
      for (final row in rows) {
        _orders.add(Order.fromSupabaseRow(row));
      }
    } catch (e) {
      debugPrint('Order load failed: $e');
      _loadFailed = true;
    }

    _isLoading = false;
    notifyListeners();
  }

  bool _lookupFailed = false;
  bool get lookupFailed => _lookupFailed;

  Future<Order?> findOrder(String orderId) async {
    final uid = _userId;
    if (uid == null) return null;

    for (final order in _orders) {
      if (order.id == orderId) return order;
    }

    _lookupFailed = false;
    try {
      final row = await SupabaseService.client
          .from('orders')
          .select(Order.selectColumns)
          .eq('id', orderId)
          .eq('customer_id', uid)
          .maybeSingle();
      if (row == null) return null;

      final order = Order.fromSupabaseRow(row);
      if (!_orders.any((existing) => existing.id == order.id)) {
        _orders.add(order);
        notifyListeners();
      }
      return order;
    } catch (e) {
      debugPrint('Order lookup failed: $e');
      _lookupFailed = true;
      return null;
    }
  }

  String? lastError;

  Future<Order?> placeOrder({
    required List<CartItem> cartItems,
    required String address,
    required String phone,
    required String name,
    String paymentMethod = 'cod',
    String? addressId,
    String? paymentId,
    String couponCode = '',
    String deliveryNote = '',
    int walletUsed = 0,
    int tip = 0,
  }) async {
    lastError = null;
    final uid = _userId;
    if (uid == null || cartItems.isEmpty) return null;

    final List<Map<String, dynamic>> placed;
    try {
      final result = await SupabaseService.client.rpc(
        'place_order',
        params: {
          'p_address': address,
          'p_address_id': addressId,
          'p_coupon_code': couponCode,
          'p_wallet_amount': walletUsed,
          'p_payment_method': paymentMethod,
          'p_payment_id': paymentId,
          'p_delivery_note': deliveryNote,
          'p_tip': tip,
        },
      );
      placed = List<Map<String, dynamic>>.from(result as List);
    } on PostgrestException catch (e) {
      debugPrint('Place order failed: ${e.message}');
      lastError = e.message;
      return null;
    } catch (e) {
      debugPrint('Place order failed: $e');
      return null;
    }

    if (placed.isEmpty) return null;

    await loadOrders();

    final ids = [for (final row in placed) row['placed_order_id'] as String];
    final totalAmount = placed.fold<double>(
      0,
      (sum, row) => sum + ((row['placed_total'] as num?)?.toDouble() ?? 0),
    );

    return Order(
      id: ids.join(', '),
      items: cartItems,
      totalAmount: totalAmount,
      address: address,
      phone: phone,
      name: name,
      dateTime: DateTime.now(),
      status: 'pending',
    );
  }

  Future<bool> updateOrderStatus(String orderId, String newStatus) async {
    final index = _orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return false;

    final before = _orders[index];
    _orders[index] = _withStatus(before, newStatus);
    notifyListeners();

    try {
      await SupabaseService.client
          .from('orders')
          .update({'status': newStatus})
          .eq('id', orderId);
      return true;
    } catch (e) {
      debugPrint('Order status update failed: $e');
      final at = _orders.indexWhere((o) => o.id == orderId);
      if (at != -1) {
        _orders[at] = before;
        notifyListeners();
      }
      return false;
    }
  }

  static Order _withStatus(Order order, String status) {
    return Order(
      id: order.id,
      items: order.items,
      totalAmount: order.totalAmount,
      address: order.address,
      phone: order.phone,
      name: order.name,
      dateTime: order.dateTime,
      status: status,
      deliveryId: order.deliveryId,
      deliveryFee: order.deliveryFee,
      walletUsed: order.walletUsed,
      tip: order.tip,
    );
  }

  StreamSubscription<List<Map<String, dynamic>>>? _listWatch;
  StreamSubscription<List<Map<String, dynamic>>>? _statusWatch;
  String? _statusWatchOrderId;

  void rewatchAllStatuses() {
    _listWatch?.cancel();
    _listWatch = null;
    watchAllStatuses();
  }

  void watchAllStatuses() {
    final uid = _userId;
    if (uid == null || _listWatch != null) return;
    _listWatch = SupabaseService.client
        .from('orders')
        .stream(primaryKey: ['id'])
        .eq('customer_id', uid)
        .listen((rows) {
          var changed = false;
          for (final row in rows) {
            final id = row['id'] as String?;
            final status = row['status'] as String?;
            if (id == null || status == null) continue;
            final index = _orders.indexWhere((o) => o.id == id);
            if (index == -1 || _orders[index].status == status) continue;
            _orders[index] = _withStatus(_orders[index], status);
            changed = true;
          }
          if (changed) notifyListeners();
        }, onError: (Object e) => debugPrint('Order list watch failed: $e'));
  }

  void watchOrderStatus(String? orderId) {
    if (_statusWatchOrderId == orderId) return;
    _statusWatch?.cancel();
    _statusWatch = null;
    _statusWatchOrderId = orderId;
    if (orderId == null) return;
    _statusWatch = SupabaseService.client
        .from('orders')
        .stream(primaryKey: ['id'])
        .eq('id', orderId)
        .listen((rows) {
          if (rows.isEmpty) return;
          final status = rows.first['status'] as String?;
          if (status == null) return;
          final index = _orders.indexWhere((o) => o.id == orderId);
          if (index == -1 || _orders[index].status == status) return;
          _orders[index] = _withStatus(_orders[index], status);
          notifyListeners();
        }, onError: (Object e) => debugPrint('Order status watch failed: $e'));
  }

  @override
  void dispose() {
    _statusWatch?.cancel();
    _listWatch?.cancel();
    super.dispose();
  }
}
