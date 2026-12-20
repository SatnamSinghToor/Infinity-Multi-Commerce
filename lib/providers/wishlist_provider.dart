// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for wishlist provider.

import 'package:material_ui/material_ui.dart';

import '../models/product.dart';
import '../services/supabase_service.dart';

class WishlistProvider extends ChangeNotifier {
  final List<Product> _wishlisted = [];
  bool _isLoading = false;

  bool _loadFailed = false;

  List<Product> get wishlistedProducts => List.unmodifiable(_wishlisted);
  bool get isLoading => _isLoading;
  bool get loadFailed => _loadFailed;

  String? get _userId => SupabaseService.client.auth.currentUser?.id;

  bool isWishlisted(String productId) {
    return _wishlisted.any((p) => p.id == productId);
  }

  int get count => _wishlisted.length;

  Future<void> loadWishlist() async {
    final uid = _userId;
    if (uid == null) return;

    _isLoading = true;
    _loadFailed = false;
    notifyListeners();

    try {
      final saved = await SupabaseService.client
          .from('wishlist_items')
          .select('product_id, created_at')
          .eq('user_id', uid)
          .order('created_at', ascending: false);
      final ids = [
        for (final row in saved)
          if (row['product_id'] is String) row['product_id'] as String,
      ];

      final products = <String, Product>{};
      if (ids.isNotEmpty) {
        final rows = await SupabaseService.client
            .from('products')
            .select(
              'id, name, description, price, discount_price, image_url, '
              'image_urls, unit, rating, is_veg, stock, seller_id, brand, '
              'categories(name)',
            )
            .inFilter('id', ids)
            .eq('is_active', true);
        for (final row in rows) {
          final product = Product.fromSupabaseRow(row);
          products[product.id] = product;
        }
      }

      _wishlisted
        ..clear()
        ..addAll([
          for (final id in ids)
            if (products[id] != null) products[id]!,
        ]);
    } catch (e) {
      debugPrint('Wishlist load failed: $e');
      _loadFailed = true;
    }

    _isLoading = false;
    notifyListeners();
  }

  void toggle(Product product) {
    if (isWishlisted(product.id)) {
      remove(product.id);
    } else {
      add(product);
    }
  }

  void add(Product product) {
    if (_wishlisted.any((p) => p.id == product.id)) return;
    _wishlisted.add(product);
    notifyListeners();

    final uid = _userId;
    if (uid == null) return;
    SupabaseService.client
        .from('wishlist_items')
        .upsert({
          'user_id': uid,
          'product_id': product.id,
        }, onConflict: 'user_id,product_id')
        .then((_) {}, onError: (e) => debugPrint('Wishlist add failed: $e'));
  }

  void remove(String productId) {
    _wishlisted.removeWhere((p) => p.id == productId);
    notifyListeners();

    final uid = _userId;
    if (uid == null) return;
    SupabaseService.client
        .from('wishlist_items')
        .delete()
        .eq('user_id', uid)
        .eq('product_id', productId)
        .then((_) {}, onError: (e) => debugPrint('Wishlist remove failed: $e'));
  }

  void resetLocal() {
    _wishlisted.clear();
    notifyListeners();
  }

  void clear() {
    _wishlisted.clear();
    notifyListeners();

    final uid = _userId;
    if (uid == null) return;
    SupabaseService.client
        .from('wishlist_items')
        .delete()
        .eq('user_id', uid)
        .then((_) {}, onError: (e) => debugPrint('Wishlist clear failed: $e'));
  }
}
