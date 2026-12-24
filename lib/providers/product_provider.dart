// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for product provider.

import 'package:material_ui/material_ui.dart';

import 'dart:async';

import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:supabase/supabase.dart'
    show PostgresChangeEvent, RealtimeChannel;

import '../models/product.dart';
import '../services/backend/backend_config.dart';
import '../services/backend/catalogue_backend.dart';
import '../services/backend/firestore_catalogue.dart';
import '../services/error_reporter.dart';
import '../services/supabase_service.dart';

class HomeChip {
  final String name;
  final IconData icon;
  final String? image;

  final Color accent;

  const HomeChip(
    this.name,
    this.icon, {
    this.image,
    this.accent = const Color(0xFF6B7280),
  });
}

const homeChips = [
  HomeChip(
    'All',
    LucideIcons300.layoutGrid,
    image: 'assets/chips/all.jpg',
    accent: Color(0xFFF97316),
  ),
  HomeChip(
    'Electronics',
    LucideIcons300.smartphone,
    image: 'assets/chips/electronics.jpg',
    accent: Color(0xFF3B82F6),
  ),
  HomeChip(
    'Beauty',
    LucideIcons300.brush,
    image: 'assets/chips/beauty.jpg',
    accent: Color(0xFFEC4899),
  ),
  HomeChip(
    'Pharmacy',
    LucideIcons300.cross,
    image: 'assets/chips/pharmacy.jpg',
    accent: Color(0xFF10B981),
  ),
  HomeChip(
    'Gifting',
    LucideIcons300.gift,
    image: 'assets/chips/gifting.jpg',
    accent: Color(0xFFEF4444),
  ),
  HomeChip(
    'Decor',
    LucideIcons300.home,
    image: 'assets/chips/decor.jpg',
    accent: Color(0xFF14B8A6),
  ),
  HomeChip(
    'Kids',
    LucideIcons300.smile,
    image: 'assets/chips/kids.jpg',
    accent: Color(0xFFA855F7),
  ),
  HomeChip(
    'Imported',
    LucideIcons300.plane,
    image: 'assets/chips/imported.jpg',
    accent: Color(0xFF0EA5E9),
  ),
];

/// One page of products from the server, with the total match count.
class ProductPage {
  final List<Product> products;
  final int total;

  const ProductPage(this.products, this.total);

  bool get hasMore => products.length < total;
}

/// One home sample, plus the first failure when all of them came back empty.
class _HomeSample {
  final List<Product> products;
  final String? error;
  final StackTrace? stack;

  const _HomeSample(this.products, {this.error, this.stack});
}

class ProductProvider extends ChangeNotifier {
  /// Products per request. The server clamps this between 1 and 60.
  static const int pageSize = 24;

  /// First screen of the home sections. Small enough for a fast start.
  static const int homeSize = 60;

  String _selectedCategory = 'All';
  String? _selectedBrand;
  String _searchQuery = '';
  bool _isLoading = false;
  bool _usingLiveData = false;

  bool _loadFailed = false;
  String? _loadError;
  RealtimeChannel? _productsChannel;
  Timer? _inventoryDebounce;

  /// Home sections read this sample. The full catalogue stays on the server.
  List<Product> _homeProducts = [];

  /// Server listing for the selected category or brand.
  List<Product> _listing = [];
  int _listingTotal = 0;
  int _listingPage = 0;
  bool _listingLoading = false;
  bool _listingFailed = false;
  bool _loadingMore = false;

  List<String> _categories = ['All'];
  List<IconData> _categoryIcons = [Iconsax.category_copy];

  Map<String, String> _categoryIds = {};

  Map<String, String> get categoryIds => Map.unmodifiable(_categoryIds);

  Map<String, String> _categoryImages = {};

  Map<String, String> _cardImages = {};

  final Map<String, int> _variantCounts = {};

  int variantCount(String productId) => _variantCounts[productId] ?? 0;

  Map<String, List<String>> _subCategories = {};

  /// Child category ids per parent id. Firestore cannot express "this category
  /// and everything under it" in one filter, so the provider resolves the tree
  /// and hands the backend an explicit id list.
  Map<String, List<String>> _childIdsByParentId = {};

  CatalogueBackend get _catalogue => FirestoreCatalogue.instance;

  ProductProvider({bool autoload = true}) {
    if (autoload) {
      _loadFromSupabase();
      _watchInventory();
    }
  }

  void _watchInventory() {
    // The Postgres channel means nothing on Firestore; a listener comes later.
    if (BackendConfig.useFirestore) return;
    _productsChannel = SupabaseService.client
        .channel('products-inventory')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'products',
          callback: (_) {
            _inventoryDebounce?.cancel();
            _inventoryDebounce = Timer(
              const Duration(milliseconds: 350),
              () => _loadFromSupabase(silent: true),
            );
          },
        )
        .subscribe((status, error) {
          if (error != null) debugPrint('Inventory realtime failed: $error');
        });
  }

  @override
  void dispose() {
    _inventoryDebounce?.cancel();
    final channel = _productsChannel;
    if (channel != null) {
      unawaited(SupabaseService.client.removeChannel(channel));
    }
    super.dispose();
  }

  bool get isLoading => _isLoading;
  bool get usingLiveData => _usingLiveData;
  bool get loadFailed => _loadFailed;

  /// The last load failure, short and technical, for the debug banner and for
  /// anyone reading the logs. Never a substitute for the friendly copy.
  String? get loadError => _loadError;
  String get selectedCategory => _selectedCategory;
  String? get selectedBrand => _selectedBrand;
  String get searchQuery => _searchQuery;
  List<Product> get allProducts => _homeProducts;
  List<String> get categories => _categories;
  List<IconData> get categoryIcons => _categoryIcons;

  /// Products of the selected category or brand, loaded page by page.
  List<Product> get filteredProducts => _listing;

  int get productTotal => _listingTotal;

  bool get listingLoading => _listingLoading;

  bool get listingFailed => _listingFailed;

  bool get loadingMore => _loadingMore;

  bool get hasMore => _listing.length < _listingTotal;

  static const noPicture = 'none';

  /// The category's own cover: `image_url` when it has one, otherwise the
  /// category-tile art stored in `icon_url`. Products in the category are not
  /// a stand-in — a shelf showing a shampoo bottle is not a Beauty cover.
  String? categoryImage(String name) {
    final url = _categoryImages[name];
    if (url == noPicture) return null;
    return url ?? _cardImages[name];
  }

  /// Just `categories.image_url`, with no tile-art fallback — for shelves that
  /// already draw the tile art as their cover.
  String? categoryPicture(String name) {
    final url = _categoryImages[name];
    return url == noPicture ? null : url;
  }

  bool pictureRemoved(String name) => _categoryImages[name] == noPicture;

  String? categoryCardImage(String name) => _cardImages[name];

  List<String> subCategoriesOf(String parent) =>
      _subCategories[parent] ?? const [];

  bool inCategoryGroup(Product product, String parent) =>
      product.category == parent ||
      subCategoriesOf(parent).contains(product.category);

  Product? getProductById(String id) {
    for (final p in _homeProducts) {
      if (p.id == id) return p;
    }
    for (final p in _listing) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> reload() => _loadFromSupabase();

  void setCategory(String category) {
    if (_selectedCategory == category) return;
    _selectedCategory = category;
    notifyListeners();
    unawaited(_refreshListing());
  }

  void setBrand(String? brand) {
    if (_selectedBrand == brand) return;
    _selectedBrand = brand;
    notifyListeners();
    unawaited(_refreshListing());
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  /// One page of products from `browse_products`.
  Future<ProductPage> fetchProducts({
    String? categoryName,
    String? subCategory,
    String? brand,
    String? sellerId,
    bool offersOnly = false,
    bool inStockOnly = false,
    String sort = 'relevance',
    int page = 1,
    int pageSize = pageSize,
  }) async {
    if (BackendConfig.useFirestore) {
      return _firestoreBrowse(
        categoryName: categoryName,
        subCategory: subCategory,
        sellerId: sellerId,
        offersOnly: offersOnly,
        inStockOnly: inStockOnly,
        sort: sort,
        page: page,
        pageSize: pageSize,
      );
    }
    final params = <String, dynamic>{
      'p_page': page,
      'p_page_size': pageSize,
      'p_sort': sort,
      'p_offers_only': offersOnly,
      'p_in_stock_only': inStockOnly,
    };

    final leaf = subCategory ?? (categoryName == 'All' ? null : categoryName);
    if (leaf != null) {
      final id = _categoryIds[leaf];
      if (id == null) return const ProductPage([], 0);
      params['p_category_id'] = id;
      params['p_include_subcategories'] = subCategory == null;
    }
    final cleanBrand = brand?.trim() ?? '';
    if (cleanBrand.isNotEmpty) params['p_brands'] = [cleanBrand];
    if (sellerId != null && sellerId.isNotEmpty) {
      params['p_seller_id'] = sellerId;
    }

    final rows = await SupabaseService.client.rpc(
      'browse_products',
      params: params,
    );
    return _pageFromRows(rows);
  }

  /// One page of results from `search_products`.
  Future<ProductPage> searchProducts(
    String query, {
    String? categoryName,
    String? subCategory,
    String? categoryId,
    String? brand,
    bool offersOnly = false,
    bool inStockOnly = false,
    String sort = 'relevance',
    int page = 1,
    int pageSize = pageSize,
  }) async {
    if (query.trim().isEmpty) return const ProductPage([], 0);
    if (BackendConfig.useFirestore) {
      return _firestoreSearch(
        query,
        categoryName: categoryName,
        subCategory: subCategory,
        categoryId: categoryId,
        offersOnly: offersOnly,
        inStockOnly: inStockOnly,
        sort: sort,
        page: page,
        pageSize: pageSize,
      );
    }
    final params = <String, dynamic>{
      'p_query': query.trim(),
      'p_page': page,
      'p_page_size': pageSize,
      'p_sort': sort,
      'p_offers_only': offersOnly,
      'p_in_stock_only': inStockOnly,
    };
    final directId = categoryId?.trim() ?? '';
    if (directId.isNotEmpty) {
      params['p_category_id'] = directId;
      params['p_include_subcategories'] = false;
    } else {
      final leaf = subCategory ?? (categoryName == 'All' ? null : categoryName);
      if (leaf != null) {
        final id = _categoryIds[leaf];
        if (id == null) return const ProductPage([], 0);
        params['p_category_id'] = id;
        params['p_include_subcategories'] = subCategory == null;
      }
    }
    final cleanBrand = brand?.trim() ?? '';
    if (cleanBrand.isNotEmpty) params['p_brands'] = [cleanBrand];
    final rows = await SupabaseService.client.rpc(
      'search_products',
      params: params,
    );
    return _pageFromRows(rows);
  }

  /// Loads the next page of the selected category or brand.
  Future<void> loadMore() async {
    if (_loadingMore || _listingLoading || _listing.length >= _listingTotal) {
      return;
    }
    _loadingMore = true;
    notifyListeners();
    try {
      final result = await fetchProducts(
        categoryName: _selectedCategory,
        brand: _selectedBrand,
        page: _listingPage + 1,
      );
      final seen = {for (final p in _listing) p.id};
      _listing.addAll(result.products.where((p) => seen.add(p.id)));
      _listingTotal = result.total;
      _listingPage += 1;
    } catch (e) {
      debugPrint('Loading more products failed: $e');
    }
    _loadingMore = false;
    notifyListeners();
  }

  Future<void> _refreshListing({bool silent = false}) async {
    if (!silent) {
      _listingLoading = true;
      notifyListeners();
    }
    _listingFailed = false;
    try {
      final result = await fetchProducts(
        categoryName: _selectedCategory,
        brand: _selectedBrand,
        page: 1,
      );
      _listing = result.products;
      _listingTotal = result.total;
      _listingPage = 1;
    } catch (e) {
      _listingFailed = true;
      _listing = [];
      _listingTotal = 0;
      _listingPage = 0;
      debugPrint('Supabase product list failed: $e');
    }
    _listingLoading = false;
    notifyListeners();
  }

  /// Category ids to query for a shelf: the leaf itself plus, when the caller
  /// wants the whole group, every child id. `null` means "no category filter",
  /// an empty list means "this category does not exist".
  List<String>? _categoryIdsFor({
    String? name,
    String? categoryId,
    required bool includeChildren,
  }) {
    final direct = categoryId?.trim() ?? '';
    if (direct.isNotEmpty) {
      if (!includeChildren) return <String>[direct];
      return <String>[direct, ...?_childIdsByParentId[direct]];
    }
    final leaf = name?.trim() ?? '';
    if (leaf.isEmpty || leaf == 'All') return null;
    final id = _categoryIds[leaf];
    if (id == null) return const <String>[];
    if (!includeChildren) return <String>[id];
    return <String>[id, ...?_childIdsByParentId[id]];
  }

  Future<ProductPage> _firestoreBrowse({
    String? categoryName,
    String? subCategory,
    String? sellerId,
    bool offersOnly = false,
    bool inStockOnly = false,
    String sort = 'relevance',
    int page = 1,
    int pageSize = ProductProvider.pageSize,
  }) async {
    final ids = _categoryIdsFor(
      name: subCategory ?? categoryName,
      includeChildren: subCategory == null,
    );
    if (ids != null && ids.isEmpty) return const ProductPage([], 0);
    final result = await _catalogue.browse(
      categoryIds: ids,
      sellerId: sellerId,
      sort: sort,
      page: page,
      pageSize: pageSize,
      offersOnly: offersOnly,
      inStockOnly: inStockOnly,
    );
    return _pageFromRows(_rowsWithTotal(result.rows, result.total));
  }

  Future<ProductPage> _firestoreSearch(
    String query, {
    String? categoryName,
    String? subCategory,
    String? categoryId,
    bool offersOnly = false,
    bool inStockOnly = false,
    String sort = 'relevance',
    int page = 1,
    int pageSize = ProductProvider.pageSize,
  }) async {
    final directId = categoryId?.trim() ?? '';
    final ids = _categoryIdsFor(
      name: subCategory ?? categoryName,
      categoryId: directId,
      includeChildren: subCategory == null && directId.isEmpty,
    );
    if (ids != null && ids.isEmpty) return const ProductPage([], 0);
    final result = await _catalogue.search(
      query,
      categoryIds: ids,
      sort: sort,
      page: page,
      pageSize: pageSize,
      offersOnly: offersOnly,
      inStockOnly: inStockOnly,
    );
    return _pageFromRows(_rowsWithTotal(result.rows, result.total));
  }

  /// `_pageFromRows` reads the match count off the first row, which is the shape
  /// the SQL function returned. Keep that contract for the Firestore path too.
  List<Map<String, dynamic>> _rowsWithTotal(
    List<Map<String, dynamic>> rows,
    int total,
  ) {
    if (rows.isEmpty) return rows;
    final copy = List<Map<String, dynamic>>.from(rows);
    copy[0] = <String, dynamic>{...copy[0], 'total_count': total};
    return copy;
  }

  ProductPage _pageFromRows(dynamic rows) {
    final list = (rows as List).cast<Map<String, dynamic>>();
    // The first row carries the match count of the main query. Fuzzy rows the
    // server appends below it can carry a different count.
    final total = list.isEmpty
        ? 0
        : ((list.first['total_count'] as num?)?.toInt() ?? list.length);
    final products = <Product>[];
    final seenIds = <String>{};
    for (final row in list) {
      // The fuzzy pass appends near-matches below the exact page, which can
      // repeat products already on it. One card per product is enough.
      final id = row['id'];
      if (id is String && !seenIds.add(id)) continue;
      try {
        products.add(_productFromRpcRow(row));
      } catch (e) {
        debugPrint('Invalid product row ignored: $e');
      }
    }
    return ProductPage(products, total);
  }

  Product _productFromRpcRow(Map<String, dynamic> row) {
    final mapped = <String, dynamic>{
      'id': row['id'],
      'name': row['name'],
      'description': row['description'],
      'price': row['original_price'] ?? row['price'],
      'discount_price': row['price'],
      'image_url': row['image_url'],
      'image_urls': row['image_urls'],
      'unit': row['unit'],
      'rating': row['rating'],
      'is_veg': row['is_veg'],
      'stock': row['stock'],
      'seller_id': row['seller_id'],
      'brand': row['brand'],
      'about_highlights': row['about_highlights'],
      'categories': {'name': row['category_name']},
    };
    return Product.fromSupabaseRow(mapped)
        .withStoreName(row['store_name'] as String?);
  }

  Future<void> _loadFromSupabase({bool silent = false}) async {
    if (!silent) _isLoading = true;
    _loadFailed = false;
    if (!silent) notifyListeners();

    try {
      // The category shelf is decoration: if it is the thing that is broken,
      // let the products through anyway. A shop that hides its catalogue
      // because a chip lost its photo is worse than a shop with one chip.
      final categoryRows = BackendConfig.useFirestore
          ? await _catalogue.categoryRows()
          : await SupabaseService.client
                .from('categories')
                .select('id, name, parent_id, sort_order, image_url, icon_url')
                .eq('is_active', true)
                .order('name');

      final topRows = categoryRows
          .where((row) => row['parent_id'] == null)
          .toList();
      final categoryNames = topRows
          .map((row) => row['name'] as String)
          .toList();

      _categoryIds = {
        for (final row in categoryRows)
          row['name'] as String: row['id'] as String,
      };

      _childIdsByParentId = {};
      for (final row in categoryRows) {
        final parentId = row['parent_id'] as String?;
        final id = row['id'] as String?;
        if (parentId == null || id == null) continue;
        (_childIdsByParentId[parentId] ??= <String>[]).add(id);
      }

      final parentNames = {
        for (final row in topRows) row['id'] as String: row['name'] as String,
      };
      final subRows =
          categoryRows
              .where((row) => parentNames.containsKey(row['parent_id']))
              .toList()
            ..sort(
              (a, b) => ((a['sort_order'] as num?) ?? 0).compareTo(
                (b['sort_order'] as num?) ?? 0,
              ),
            );
      _subCategories = {};
      for (final row in subRows) {
        final parent = parentNames[row['parent_id']]!;
        (_subCategories[parent] ??= []).add(row['name'] as String);
      }

      _cardImages = {
        for (final row in categoryRows)
          if (((row['icon_url'] as String?) ?? '').isNotEmpty)
            row['name'] as String: row['icon_url'] as String,
      };
      _categoryImages = {
        for (final row in categoryRows)
          if (((row['image_url'] as String?) ?? '').isNotEmpty)
            row['name'] as String: row['image_url'] as String,
      };

      _categories = ['All', ...categoryNames];
      _categoryIcons = [
        Iconsax.category_copy,
        ...categoryNames.map(_iconForCategory),
      ];
    } catch (e, stack) {
      debugPrint('Loading categories failed, keeping the shelves: $e');
      unawaited(ErrorReporter.report(e, stack, source: 'catalogue.categories'));
    }

    // Products are the shop. Only their own failure marks the load as failed.
    final sample = await _loadHomeProducts();
    if (sample.error != null) {
      _loadFailed = true;
      _loadError = sample.error;
      debugPrint('Supabase product load failed: ${sample.error}');
      unawaited(
        ErrorReporter.report(
          Exception(sample.error),
          sample.stack,
          source: 'catalogue.products',
        ),
      );
    } else {
      _homeProducts = sample.products;
      _usingLiveData = true;
      _loadError = null;

      if (_selectedCategory != 'All' || _selectedBrand != null) {
        await _refreshListing(silent: true);
      }
    }

    if (!silent) _isLoading = false;
    notifyListeners();
  }

  /// A small sample per top-level category, so the home sections have
  /// something to show without downloading the whole catalogue.
  Future<_HomeSample> _loadHomeProducts() async {
    if (BackendConfig.useFirestore) {
      // Firestore bills per document read, so the per-category sample (one
      // query per shelf) would cost ~100 reads per home load. One page of the
      // newest products, grouped by category on the client, is 60.
      try {
        final page = await fetchProducts(page: 1, pageSize: homeSize);
        if (page.products.isEmpty) {
          return const _HomeSample(
            <Product>[],
            error: 'The catalogue is empty in Firestore',
          );
        }
        return _HomeSample(page.products);
      } catch (e, stack) {
        return _HomeSample(const <Product>[], error: '$e', stack: stack);
      }
    }
    final parents = _categories.skip(1).toList();
    String? failure;
    StackTrace? failureStack;
    Future<List<Product>> sample({
      String? category,
      int size = homeSize,
    }) async {
      try {
        final page = await fetchProducts(
          categoryName: category,
          page: 1,
          pageSize: size,
        );
        return page.products;
      } catch (e, stack) {
        failure ??= '$e';
        failureStack ??= stack;
        debugPrint('Home sample failed for ${category ?? 'All'}: $e');
        return const <Product>[];
      }
    }

    final pages = parents.isEmpty
        ? <List<Product>>[await sample(size: homeSize)]
        : await Future.wait([
            sample(size: 24),
            for (final name in parents) sample(category: name, size: 8),
          ]);

    final seen = <String>{};
    final products = <Product>[
      for (final page in pages)
        for (final product in page)
          if (seen.add(product.id)) product,
    ];
    if (products.isNotEmpty) return _HomeSample(products);
    return _HomeSample(const <Product>[], error: failure, stack: failureStack);
  }

  IconData _iconForCategory(String name) {
    final n = name.toLowerCase();
    if (n.contains('fruit') || n.contains('veg')) return Iconsax.apple_copy;
    if (n.contains('bakery')) return Iconsax.cake_copy;
    if (n.contains('snack') || n.contains('drink')) return Iconsax.glass_copy;
    if (n.contains('electronic')) return Iconsax.mobile_copy;
    if (n.contains('pharma')) return Iconsax.hospital_copy;
    if (n.contains('fashion') || n.contains('beauty')) return Iconsax.bag_copy;
    if (n.contains('toy')) return Iconsax.game_copy;
    if (n.contains('baby')) return Iconsax.heart_copy;
    if (n.contains('grocery')) return Iconsax.shopping_bag_copy;
    return Iconsax.category_copy;
  }
}
