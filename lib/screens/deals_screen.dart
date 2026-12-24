// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for deals screen.

import 'package:material_ui/material_ui.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/product_provider.dart';
import '../utils/constants.dart';
import '../widgets/gradient_app_bar.dart';
import '../widgets/product_card.dart';
import '../widgets/role_common.dart';
import '../screens/product_detail_screen.dart';
import '../widgets/pressable.dart';

class DealsScreen extends StatefulWidget {
  const DealsScreen({super.key});

  @override
  State<DealsScreen> createState() => _DealsScreenState();
}

class _DealsScreenState extends State<DealsScreen> {
  final _scroll = ScrollController();

  int _selectedFilter = 0;
  List<Product> _products = [];
  int _total = 0;
  int _page = 0;
  bool _loading = true;
  bool _loadingMore = false;
  bool _failed = false;
  int _request = 0;

  static const _filters = [
    'All Deals',
    'Biggest Discount',
    'Fresh Picks',
    'Bestsellers',
  ];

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

  Future<ProductPage> _fetch(int page) {
    return context.read<ProductProvider>().fetchProducts(
      categoryName: _selectedFilter == 2 ? 'Fruits & Vegetables' : null,
      offersOnly: true,
      sort: _selectedFilter == 3 ? 'rating' : 'discount',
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
      debugPrint('Loading deals failed: $e');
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
      debugPrint('Loading more deals failed: $e');
    }
    if (mounted && request == _request) {
      setState(() => _loadingMore = false);
    }
  }

  void _selectFilter(int index) {
    if (_selectedFilter == index) return;
    setState(() => _selectedFilter = index);
    _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      appBar: GradientAppBar(
        title: const Text(
          'Deals & Offers',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          _buildFilterBar(),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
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
      return RoleEmpty(
        icon: _failed ? Iconsax.wifi_square_copy : Iconsax.tag_copy,
        title: _failed ? 'Could not load deals' : 'No deals right now',
        message: _failed ? 'Check your connection and try again.' : 'Fresh offers land here — check back soon, or browse the shop for what you need.',
      );
    }
    final best = _products
        .map((p) => p.discountPercent)
        .reduce((a, b) => a > b ? a : b);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$_total deals',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: Colors.grey[600],
                ),
              ),
              Text(
                'Up to $best% OFF',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppConstants.primaryColor,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return GridView.builder(
                controller: _scroll,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                // Clipped so scrolled cards cannot paint over the header.
                gridDelegate: ProductCardMetrics.delegate(
                  width: constraints.maxWidth - 24,
                ),
                itemCount: _products.length + (_loadingMore ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index >= _products.length) {
                    return const Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    );
                  }
                  if (index >= _products.length - 2) {
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => _loadMore(),
                    );
                  }
                  final product = _products[index];
                  return GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              ProductDetailScreen(productId: product.id),
                        ),
                      );
                    },
                    child: ProductCard(product: product),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFilterBar() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(_filters.length, (index) {
          final isSelected = _selectedFilter == index;
          return Pressable(
            child: GestureDetector(
              onTap: () => _selectFilter(index),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppConstants.primaryColor
                      : AppConstants.backgroundColor,
                  borderRadius: BorderRadius.circular(10),
                  border: isSelected
                      ? null
                      : Border.all(color: Colors.grey.shade300),
                ),
                child: Text(
                  _filters[index],
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected
                        ? Colors.white
                        : AppConstants.textSecondaryColor,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
