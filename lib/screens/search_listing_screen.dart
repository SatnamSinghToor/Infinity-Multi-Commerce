// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T00:00:00Z | Description: Full grid of results for one search shelf.

import 'package:material_ui/material_ui.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../providers/product_provider.dart';
import '../utils/constants.dart';
import '../widgets/listing_common.dart';
import '../widgets/product_card.dart';
import '../widgets/product_grid_skeleton.dart';
import 'product_detail_screen.dart';

class SearchListingScreen extends StatefulWidget {
  final String query;
  final String title;
  final String? categoryId;
  final String? categoryName;
  final String? brand;

  const SearchListingScreen({
    super.key,
    required this.query,
    required this.title,
    this.categoryId,
    this.categoryName,
    this.brand,
  });

  @override
  State<SearchListingScreen> createState() => _SearchListingScreenState();
}

class _SearchListingScreenState extends State<SearchListingScreen> {
  final _scroll = ScrollController();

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
    return context.read<ProductProvider>().searchProducts(
      widget.query,
      categoryId: widget.categoryId,
      categoryName: widget.categoryName,
      brand: widget.brand,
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
      debugPrint('Loading search shelf failed: $e');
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
      final added = result.products.where((p) => seen.add(p.id)).toList();
      setState(() {
        _products.addAll(added);
        _total = added.isEmpty ? _products.length : result.total;
        _page += 1;
      });
    } catch (e) {
      debugPrint('Loading more search shelf results failed: $e');
    }
    if (mounted && request == _request) {
      setState(() => _loadingMore = false);
    }
  }

  Future<void> _pickSort() async {
    final chosen = await showSortSheet(context, _sort);
    if (chosen == null || chosen == _sort) return;
    setState(() => _sort = chosen);
    await _load(reset: true);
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
    final l10n = AppLocalizations.of(context);
    final hasCartPill = context.watch<CartProvider>().itemCount > 0;
    final countLabel = !_loading && _total > 0
        ? l10n.searchResultsFound(_total)
        : null;

    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      body: Stack(
        children: [
          Column(
            children: [
              ListingHeader(title: widget.title, subtitle: countLabel ?? ''),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => _load(reset: true),
                  child: CustomScrollView(
                    controller: _scroll,
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: ListingFilterRow(
                          sort: _sort,
                          offersOnly: _offersOnly,
                          inStockOnly: _inStockOnly,
                          onSortTap: _pickSort,
                          onOffersTap: _toggleOffers,
                          onInStockTap: _toggleInStock,
                        ),
                      ),
                      if (_loading)
                        const SliverToBoxAdapter(
                          child: ProductGridSkeleton(
                            itemCount: 4,
                            padding: EdgeInsets.fromLTRB(12, 8, 12, 0),
                          ),
                        )
                      else if (_products.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: ListingEmpty(
                            filtered: _offersOnly || _inStockOnly || _failed,
                          ),
                        )
                      else
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            12,
                            4,
                            12,
                            hasCartPill ? 120 : 24,
                          ),
                          sliver: SliverLayoutBuilder(
                            builder: (context, constraints) {
                              return SliverGrid(
                                gridDelegate: ProductCardMetrics.delegate(
                                  width: constraints.crossAxisExtent,
                                ),
                                delegate: SliverChildBuilderDelegate((
                                  context,
                                  i,
                                ) {
                                  if (i >= _products.length - 2) {
                                    WidgetsBinding.instance
                                        .addPostFrameCallback(
                                          (_) => _loadMore(),
                                        );
                                  }
                                  return ProductCard(
                                    product: _products[i],
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ProductDetailScreen(
                                          productId: _products[i].id,
                                        ),
                                      ),
                                    ),
                                  );
                                }, childCount: _products.length),
                              );
                            },
                          ),
                        ),
                      if (_loadingMore)
                        const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Center(
                              child: SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 16,
            child: SafeArea(top: false, child: ViewCartPill()),
          ),
        ],
      ),
    );
  }
}
