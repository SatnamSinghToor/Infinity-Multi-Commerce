// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for product list screen.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../providers/product_provider.dart';
import '../utils/constants.dart';
import '../widgets/listing_common.dart';
import '../widgets/product_card.dart';
import 'product_detail_screen.dart';

class ProductListScreen extends StatefulWidget {
  final String title;
  final String? subtitle;

  /// Server filters. The list asks the server for each page.
  final String? brand;
  final String? sellerId;

  final Widget? header;
  final String emptyMessage;

  const ProductListScreen({
    super.key,
    required this.title,
    this.subtitle,
    this.brand,
    this.sellerId,
    this.header,
    this.emptyMessage = 'No products here yet',
  });

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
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
    return context.read<ProductProvider>().fetchProducts(
      brand: widget.brand,
      sellerId: widget.sellerId,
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
      debugPrint('Loading more products failed: $e');
    }
    if (mounted && request == _request) {
      setState(() => _loadingMore = false);
    }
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
    final l10n = AppLocalizations.of(context);
    final hasCartPill = context.watch<CartProvider>().itemCount > 0;
    final countLabel = !_loading && _total > 0
        ? l10n.homeProductCount(_total)
        : null;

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
              Column(
                children: [
                  ListingHeader(
                    title: widget.title,
                    subtitle: widget.subtitle ?? countLabel,
                  ),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () => _load(reset: true),
                      child: CustomScrollView(
                        controller: _scroll,
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          if (widget.header != null)
                            SliverToBoxAdapter(child: widget.header),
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
                              child: Padding(
                                padding: EdgeInsets.all(32),
                                child: Center(
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            )
                          else if (_products.isEmpty)
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: ListingEmpty(
                                filtered:
                                    _offersOnly || _inStockOnly || _failed,
                                message: _failed ? null : widget.emptyMessage,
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
        ),
      ),
    );
  }
}
