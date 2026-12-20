// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for category listing screen.

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/product_provider.dart';
import '../utils/constants.dart';
import '../widgets/category_tile.dart';
import '../widgets/listing_common.dart';
import '../widgets/product_card.dart';
import 'product_detail_screen.dart';
import '../widgets/pressable.dart';

class CategoryListingScreen extends StatefulWidget {
  final String title;

  final String? initialCategory;

  const CategoryListingScreen({
    super.key,
    required this.title,
    this.initialCategory,
  });

  @override
  State<CategoryListingScreen> createState() => _CategoryListingScreenState();
}

class _CategoryListingScreenState extends State<CategoryListingScreen> {
  static const _railWidth = 86.0;

  final _scroll = ScrollController();

  String? _selected;
  ListingSort _sort = ListingSort.relevance;
  bool _offersOnly = false;
  bool _inStockOnly = false;

  List<Product> _products = [];
  int _total = 0;
  int _page = 0;
  bool _loading = true;
  bool _loadingMore = false;
  bool _failed = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialCategory;
    _scroll.addListener(_onScroll);
    _load(reset: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 500) {
      _loadMore();
    }
  }

  String get _sortParam {
    switch (_sort) {
      case ListingSort.relevance:
        return 'relevance';
      case ListingSort.priceLow:
        return 'price_low';
      case ListingSort.priceHigh:
        return 'price_high';
      case ListingSort.rating:
        return 'rating';
      case ListingSort.discount:
        return 'discount';
    }
  }

  Future<ProductPage> _fetch(int page) {
    return context.read<ProductProvider>().fetchProducts(
      categoryName: widget.title,
      subCategory: _selected,
      offersOnly: _offersOnly,
      inStockOnly: _inStockOnly,
      sort: _sortParam,
      page: page,
    );
  }

  Future<void> _load({bool reset = false}) async {
    final request = ++_request;
    if (reset) {
      setState(() {
        _loading = true;
        _failed = false;
        _products = [];
        _total = 0;
        _page = 0;
      });
    }
    try {
      final result = await _fetch(1);
      if (!mounted || request != _request) return;
      setState(() {
        _products = result.products;
        _total = result.total;
        _page = 1;
        _loading = false;
      });
    } catch (e) {
      debugPrint('Loading category products failed: $e');
      if (!mounted || request != _request) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _loading || _products.length >= _total) return;
    final request = _request;
    setState(() => _loadingMore = true);
    try {
      final result = await _fetch(_page + 1);
      if (!mounted || request != _request) return;
      final seen = {for (final p in _products) p.id};
      setState(() {
        _products.addAll(result.products.where((p) => seen.add(p.id)));
        _total = result.total;
        _page += 1;
      });
    } catch (e) {
      debugPrint('Loading more category products failed: $e');
    }
    if (mounted && request == _request) {
      setState(() => _loadingMore = false);
    }
  }

  void _select(String? name) {
    if (_selected == name) return;
    setState(() => _selected = name);
    _load(reset: true);
  }

  Future<void> _pickSort() async {
    final chosen = await showSortSheet(context, _sort);
    if (chosen == null || chosen == _sort) return;
    setState(() => _sort = chosen);
    _load(reset: true);
  }

  void _toggleOffers() {
    setState(() => _offersOnly = !_offersOnly);
    _load(reset: true);
  }

  void _toggleInStock() {
    setState(() => _inStockOnly = !_inStockOnly);
    _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: AppConstants.backgroundColor,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: DarkStatusBar(
        child: Scaffold(
          backgroundColor: AppConstants.backgroundColor,
          body: Stack(
            children: [
              RefreshIndicator(
                onRefresh: () => _load(reset: true),
                child: Column(
                  children: [
                    ListingHeader(
                      title: widget.title,
                      bottom: ListingFilterRow(
                        sort: _sort,
                        offersOnly: _offersOnly,
                        inStockOnly: _inStockOnly,
                        onSortTap: _pickSort,
                        onOffersTap: _toggleOffers,
                        onInStockTap: _toggleInStock,
                      ),
                    ),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (provider.subCategoriesOf(widget.title).isNotEmpty)
                            _buildRail(provider),
                          Expanded(child: _buildContent()),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Positioned(
                left: 0,
                right: 0,
                bottom: 16,
                child: SafeArea(top: false, child: ViewCartPill()),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRail(ProductProvider provider) {
    final entries = <String?>[null, ...provider.subCategoriesOf(widget.title)];
    return Container(
      width: _railWidth,
      color: Colors.white,
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 110),
        itemCount: entries.length,
        itemBuilder: (context, i) {
          final name = entries[i];
          final selected = name == _selected;
          return Pressable(
            child: GestureDetector(
              onTap: () => _select(name),
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
                decoration: BoxDecoration(
                  color: selected
                      ? AppConstants.primaryColor.withValues(alpha: 0.07)
                      : Colors.transparent,
                  border: Border(
                    left: BorderSide(
                      width: 4,
                      color: selected
                          ? AppConstants.primaryColor
                          : Colors.transparent,
                    ),
                  ),
                ),
                child: Column(
                  children: [
                    SizedBox(
                      width: 56,
                      height: 56,
                      child: name == null
                          ? const CategoryArt(
                              imageUrl: null,
                              icon: Iconsax.category_copy,
                              tint: Color(0xFFF2F2F2),
                              circle: true,
                              iconSize: 26,
                            )
                          : CategoryArt(
                              imageUrl: provider.categoryImage(name),
                              icon: categoryIcon(provider, name),
                              tint:
                                  categoryTints[(i - 1) % categoryTints.length],
                              circle: true,
                              iconSize: 26,
                            ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      name == null ? 'All' : breakableName(name),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 10.5,
                        height: 1.2,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: selected
                            ? AppConstants.primaryColor
                            : AppConstants.textPrimaryColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildContent() {
    if (_loading) {
      return const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    if (_products.isEmpty) {
      return ListingEmpty(filtered: _offersOnly || _inStockOnly || _failed);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        return GridView.builder(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 120),
          // Clipped on purpose: an unclipped grid lets scrolled cards paint
          // over the header and the status bar instead of sliding under them.
          gridDelegate: ProductCardMetrics.delegate(
            width: constraints.maxWidth - 20,
          ),
          itemCount: _products.length + (_loadingMore ? 1 : 0),
          itemBuilder: (context, i) {
            if (i >= _products.length) {
              return const Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              );
            }
            if (i >= _products.length - 2) {
              WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());
            }
            return ProductCard(
              product: _products[i],
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      ProductDetailScreen(productId: _products[i].id),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
