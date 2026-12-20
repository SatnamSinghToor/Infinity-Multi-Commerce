// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T00:00:00Z | Description: Application source for search browse rails.

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/product_provider.dart';
import '../screens/category_listing_screen.dart';
import '../screens/product_detail_screen.dart';
import '../utils/constants.dart';
import 'app_network_image.dart';
import 'pressable.dart';
import 'product_card.dart';
import 'product_grid_skeleton.dart';

/// Zepto-style product rails used by the search screen: one horizontal shelf of
/// big product cards per category, each closed by a "See all <category>" row.
class SearchBrowseRails extends StatefulWidget {
  /// Category to float to the top, e.g. when arriving from a category page.
  final String? initialCategory;

  /// Room kept free at the bottom for the floating cart pill and mic.
  final double bottomPadding;

  const SearchBrowseRails({
    super.key,
    this.initialCategory,
    this.bottomPadding = 120,
  });

  @override
  State<SearchBrowseRails> createState() => _SearchBrowseRailsState();
}

class _SearchBrowseRailsState extends State<SearchBrowseRails> {
  static const int _maxSections = 12;
  static const int _maxCards = 8;

  bool _askedForCatalogue = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_askedForCatalogue) return;
    _askedForCatalogue = true;
    final provider = context.read<ProductProvider>();
    if (provider.allProducts.isEmpty && !provider.isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) provider.reload();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();
    final sections = _sections(provider);
    final double cardWidth = (MediaQuery.sizeOf(context).width * 0.5)
        .clamp(168.0, 198.0)
        .toDouble();

    if (sections.isEmpty) {
      return RefreshIndicator(
        onRefresh: provider.reload,
        child: provider.isLoading
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(bottom: widget.bottomPadding),
                children: const [ProductGridSkeleton(itemCount: 4)],
              )
            : _buildEmpty(context, provider),
      );
    }

    return RefreshIndicator(
      onRefresh: provider.reload,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          for (final section in sections)
            SliverToBoxAdapter(
              child: _SectionRail(
                section: section,
                cardWidth: cardWidth,
                onSeeAll: () => _openSection(context, section),
              ),
            ),
          SliverToBoxAdapter(
            child: SizedBox(height: widget.bottomPadding),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty(BuildContext context, ProductProvider provider) {
    final bool failed = provider.loadFailed;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(24, 40, 24, widget.bottomPadding),
      children: [
        Icon(
          failed ? Iconsax.danger_copy : Iconsax.shopping_bag_copy,
          size: 64,
          color: const Color(0xFFD7DCE4),
        ),
        const SizedBox(height: 14),
        Text(
          failed ? 'Could not load your list' : 'Your list is getting ready',
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppConstants.textPrimaryColor,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          failed
              ? 'Check your connection and try again.'
              : 'Popular picks will show up here in a moment.',
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: 12.5,
            height: 1.4,
            color: AppConstants.textSecondaryColor,
          ),
        ),
        const SizedBox(height: 22),
        SizedBox(
          height: 46,
          child: Pressable(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppConstants.primaryColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppConstants.buttonRadius),
                ),
              ),
              onPressed: () => provider.reload(),
              child: Text(
                'Reload list',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _openSection(BuildContext context, _ShoppingSection section) {
    final bool isParentOnly = section.parent == section.title;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CategoryListingScreen(
          title: isParentOnly ? section.parent : section.title,
          initialCategory: isParentOnly ? null : section.title,
        ),
      ),
    );
  }

  /// One rail per product category, busiest first.
  List<_ShoppingSection> _sections(ProductProvider provider) {
    final Map<String, List<Product>> byCategory = {};
    for (final product in provider.allProducts) {
      if (!product.isAvailable) continue;
      if ((product.imageUrl ?? '').isEmpty) continue;
      byCategory.putIfAbsent(product.category, () => []).add(product);
    }

    final sections = <_ShoppingSection>[
      for (final entry in byCategory.entries)
        if (entry.value.length >= 2)
          _ShoppingSection(
            title: entry.key,
            parent: _parentOf(provider, entry.key),
            products: _pick(entry.value),
          ),
    ];

    sections.sort((a, b) {
      final int bySize = b.products.length.compareTo(a.products.length);
      return bySize != 0 ? bySize : a.title.compareTo(b.title);
    });

    final opened = widget.initialCategory?.toLowerCase();
    if (opened != null) {
      final int index = sections.indexWhere(
        (s) =>
            s.title.toLowerCase() == opened || s.parent.toLowerCase() == opened,
      );
      if (index > 0) sections.insert(0, sections.removeAt(index));
    }

    return sections.take(_maxSections).toList();
  }

  /// Best rated and best discounted first, but never more than [_maxCards].
  List<Product> _pick(List<Product> products) {
    final ranked = List<Product>.of(products)
      ..sort((a, b) {
        final int byRating = b.rating.compareTo(a.rating);
        if (byRating != 0) return byRating;
        return b.discountPercent.compareTo(a.discountPercent);
      });
    return ranked.take(_maxCards).toList();
  }

  String _parentOf(ProductProvider provider, String category) {
    for (final parent in provider.categories.skip(1)) {
      if (parent == category) return parent;
      if (provider.subCategoriesOf(parent).contains(category)) return parent;
    }
    return category;
  }
}

class _ShoppingSection {
  final String title;
  final String parent;
  final List<Product> products;

  const _ShoppingSection({
    required this.title,
    required this.parent,
    required this.products,
  });
}

class _SectionRail extends StatelessWidget {
  static const Color _inkPrimary = Color(0xFF20252E);

  final _ShoppingSection section;
  final double cardWidth;
  final VoidCallback onSeeAll;

  const _SectionRail({
    required this.section,
    required this.cardWidth,
    required this.onSeeAll,
  });

  @override
  Widget build(BuildContext context) {
    final double railHeight = ProductCardMetrics.cellHeight(
      cardWidth,
      dense: false,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 10),
          child: Text(
            section.title.replaceAll('/', ' & '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: 21,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: _inkPrimary,
              letterSpacing: -0.6,
            ),
          ),
        ),
        SizedBox(
          height: railHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            clipBehavior: Clip.none,
            itemCount: section.products.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final product = section.products[index];
              return SizedBox(
                width: cardWidth,
                child: ProductCard(
                  product: product,
                  dense: false,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProductDetailScreen(productId: product.id),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        _SeeAllPill(
          label: 'See all ${section.title}',
          products: section.products,
          onTap: onSeeAll,
        ),
      ],
    );
  }
}

/// Light blue strip with three product thumbnails: "See all Shampoo ›".
class _SeeAllPill extends StatelessWidget {
  static const Color _tint = Color(0xFFF3F5FB);
  static const Color _tintLine = Color(0xFFE2E7F3);

  final String label;
  final List<Product> products;
  final VoidCallback onTap;

  const _SeeAllPill({
    required this.label,
    required this.products,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final int thumbs = products.length < 3 ? products.length : 3;
    final double thumbsWidth = thumbs == 0 ? 0 : 32.0 + (thumbs - 1) * 18.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 2),
      child: Pressable(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: 52,
            decoration: BoxDecoration(
              color: _tint,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _tintLine),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (thumbs > 0) ...[
                  SizedBox(
                    width: thumbsWidth,
                    height: 32,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        for (var i = 0; i < thumbs; i++)
                          Positioned(
                            left: i * 18.0,
                            child: Container(
                              width: 32,
                              height: 32,
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(color: _tintLine),
                              ),
                              child: ClipOval(
                                child: AppNetworkImage(
                                  products[i].imageUrl ?? '',
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) =>
                                      const SizedBox.shrink(),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppConstants.textPrimaryColor,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Iconsax.arrow_right_3_copy,
                  size: 16,
                  color: Color(0xFF3B4657),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
