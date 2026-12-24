// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for product card.

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../models/product_variant.dart';
import '../providers/cart_provider.dart';
import '../providers/wishlist_provider.dart';
import '../utils/unit_price.dart';
import 'app_network_image.dart';
import 'edit_tools.dart';
import 'product_hero.dart';
import 'variant_sheet.dart';

class ProductCardMetrics {
  ProductCardMetrics._();

  static const double cardRadius = 14;

  static const double controlRadius = 10;
  static const double actionButtonHeight = 48.0;
  static const double gridSpacing = 16;
  static const double gridRunSpacing = 18;

  static double imageHeight(double cardWidth, {required bool dense}) {
    final double height = cardWidth * (dense ? 1.16 : 1.28);
    return (dense ? height.clamp(132.0, 200.0) : height.clamp(188.0, 280.0))
        .toDouble();
  }

  static double footerHeight({required bool dense}) => dense ? 36.0 : 60.0;

  static double metadataHeight({required bool dense}) => dense ? 132.0 : 154.0;

  static double actionOverhang(bool dense) => 10;

  static double cellHeight(double cardWidth, {required bool dense}) {
    return imageHeight(cardWidth, dense: dense) +
        footerHeight(dense: dense) +
        metadataHeight(dense: dense) +
        8 +
        actionOverhang(dense);
  }

  static SliverGridDelegate delegate({
    required double width,
    int columns = 2,
    bool dense = true,
  }) {
    final double spacing = columns > 2 ? 12.0 : gridSpacing;
    final double runSpacing = columns > 2 ? 14.0 : gridRunSpacing;
    final double cardWidth = (width - spacing * (columns - 1)) / columns;

    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      crossAxisSpacing: spacing,
      mainAxisSpacing: runSpacing,
      mainAxisExtent: cellHeight(cardWidth, dense: dense),
    );
  }
}

class ProductCard extends StatefulWidget {
  static const addKey = Key('product-card-add');
  static const stepperKey = Key('product-card-stepper');

  final Product product;
  final ProductVariant? selectedVariant;
  final bool dense;
  final bool richMeta;
  final VoidCallback? onTap;
  final VoidCallback? onFavoriteTap;
  final bool showFavorite;

  const ProductCard({
    super.key,
    required this.product,
    this.selectedVariant,
    this.dense = true,
    this.richMeta = false,
    this.onTap,
    this.onFavoriteTap,
    this.showFavorite = true,
  });

  @override
  State<ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<ProductCard> {
  final Object _heroTag = Object();
  ProductVariant? _activeVariant;

  Product get product => widget.product;
  bool get dense => widget.dense;
  VoidCallback? get onTap => widget.onTap;
  VoidCallback? get onFavoriteTap => widget.onFavoriteTap;
  bool get showFavorite => widget.showFavorite;

  static const Color _orange = Color(0xFF0E9F18);
  static const Color _orangeDark = Color(0xFF0A7F12);
  static const Color _peachOptionBg = Color(0xFFEAF7EA);
  static const Color _vegGreen = Color(0xFF237A35);
  static const Color _nonVegRed = Color(0xFFD32F2F);
  static const Color _discountBlue = Color(0xFF2F6FC9);
  static const Color _inkPrimary = Color(0xFF20252E);
  static const Color _inkSecondary = Color(0xFF68717E);
  static const Color _mrpMuted = Color(0xFF747C88);
  static const Color _line = Color(0xFFE3E6EB);
  static const Color _footerBg = Color(0xFFF7F8F7);
  static const Color _starYellow = Color(0xFFFFC93D);
  static const Color _starEmpty = Color(0xFFE3E6EB);
  static const Color _clockSlate = Color(0xFF8B94A2);
  static const Color _unitPriceInk = Color(0xFF535B68);
  static const Color _tagBg = Color(0xFFF2F8EB);
  static const Color _tagBorder = Color(0xFFDDEACB);
  static const Color _tagInk = Color(0xFF243024);
  static const Color _canvasTop = Color(0xFFFCFDFC);
  static const Color _canvasBottom = Color(0xFFF0F3EF);

  @override
  void initState() {
    super.initState();
    _activeVariant = widget.selectedVariant ?? product.firstAvailableVariant;
  }

  @override
  void didUpdateWidget(covariant ProductCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedVariant != oldWidget.selectedVariant) {
      _activeVariant = widget.selectedVariant ?? product.firstAvailableVariant;
    }
  }

  bool get hasMultipleOptions => product.variants.length > 1;

  ProductVariant? get currentVariant =>
      _activeVariant ?? product.firstAvailableVariant;

  int get currentQuantity {
    final cart = context.watch<CartProvider>();
    return cart.getQuantity(product.id, variantId: currentVariant?.id);
  }

  @override
  Widget build(BuildContext context) {
    debugPrint(
      '[pcard] build ${product.name} qty=${context.watch<CartProvider>().getQuantity(product.id, variantId: currentVariant?.id)} variant=${currentVariant?.id}',
    );
    Widget card = LayoutBuilder(
      builder: (context, constraints) {
        final double width =
            constraints.maxWidth.isFinite && constraints.maxWidth > 0
            ? constraints.maxWidth
            : 163.0;
        return _buildCardContent(context, width);
      },
    );

    card = ProductEditPencil(product: product, child: card);

    return Listener(
      onPointerDown: (_) => ProductHero.handOver(product.id, _heroTag),
      child: card,
    );
  }

  Widget _buildCardContent(BuildContext context, double width) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildVisualCard(context, width),
        GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: _buildMetadata(context, width),
        ),
      ],
    );
  }

  Widget _buildVisualCard(BuildContext context, double width) {
    final variant = currentVariant;
    final String variantLabel = variant?.label ?? product.unit;
    final int qty = currentQuantity;
    final bool isAdded = qty > 0;
    final bool soldOut = !product.isAvailable || product.stock <= 0;

    final bool compact = widget.richMeta;
    final double imageHeight = ProductCardMetrics.imageHeight(
      width,
      dense: dense,
    );
    final double footerHeight = compact
        ? 32.0
        : ProductCardMetrics.footerHeight(dense: dense);
    final double btnWidth = compact
        ? (width * 0.5).clamp(50.0, 68.0).toDouble()
        : (width * 0.5).clamp(84.0, 100.0).toDouble();

    final double btnHeight = compact
        ? footerHeight + (hasMultipleOptions ? 10 : 6)
        : footerHeight + 10;
    final double controlTop = compact ? imageHeight - 2.5 : imageHeight - 3.75;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(ProductCardMetrics.cardRadius),
        border: Border.all(color: _line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F1C2532),
            blurRadius: 7,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onTap: onTap,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: imageHeight,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(ProductCardMetrics.cardRadius),
                    ),
                    color: compact ? Colors.white : _footerBg,
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            compact ? 8 : (dense ? 12 : 18),
                            compact ? 8 : (dense ? 10 : 16),
                            compact ? 8 : (dense ? 12 : 18),
                            compact ? 18 : (dense ? 22 : 28),
                          ),
                          child: Opacity(
                            opacity: soldOut ? 0.45 : 1,
                            child: Hero(tag: _heroTag, child: _buildPhoto()),
                          ),
                        ),
                      ),
                      if (soldOut)
                        Positioned(
                          left: 10,
                          bottom: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'Sold out',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      if (showFavorite)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: _buildWishlistButton(),
                        ),
                      Positioned(
                        bottom: dense ? 10 : 14,
                        left: dense ? 10 : 14,
                        child: _buildCarouselDots(),
                      ),
                      if (product.isFood)
                        Positioned(
                          bottom: dense ? 10 : 13,
                          right: dense ? 10 : 14,
                          child: _buildVegBadge(),
                        ),
                    ],
                  ),
                ),
              ),
              Container(height: 1, color: _line),
              GestureDetector(
                onTap: onTap,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: footerHeight,
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(ProductCardMetrics.cardRadius),
                    ),

                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [_canvasTop, _canvasBottom],
                    ),
                  ),
                  padding: EdgeInsets.only(
                    left: compact ? 8 : (dense ? 12 : 16),
                    right: btnWidth + (compact ? 6 : 10),
                  ),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    variantLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: compact ? 12.5 : (dense ? 14 : 18),
                      fontWeight: FontWeight.w600,
                      color: _inkPrimary,
                      letterSpacing: compact ? -0.15 : -0.4,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            top: controlTop,
            right: compact ? -3 : -5,
            child: _buildActionControl(
              btnWidth: btnWidth,
              btnHeight: btnHeight,
              qty: qty,
              isAdded: isAdded,
              soldOut: soldOut,
              compact: compact,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhoto() {
    final gallery = product.gallery;
    final url = gallery.isNotEmpty ? gallery.first : (product.imageUrl ?? '');

    if (url.isEmpty) {
      return _buildPlaceholder();
    }

    return AppNetworkImage(
      url,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => _buildPlaceholder(),
    );
  }

  Widget _buildPlaceholder() {
    return Center(
      child: Text(
        product.name.isNotEmpty ? product.name[0] : '?',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.poppins(
          fontSize: dense ? 32 : 44,
          fontWeight: FontWeight.w600,
          color: Colors.grey.withValues(alpha: 0.5),
        ),
      ),
    );
  }

  Widget _buildWishlistButton() {
    final bool wished = context.watch<WishlistProvider>().isWishlisted(
      product.id,
    );

    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        if (onFavoriteTap != null) {
          onFavoriteTap!();
        } else {
          context.read<WishlistProvider>().toggle(product);
        }
      },
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: dense ? 30 : 34,
        height: dense ? 30 : 34,
        child: Icon(
          wished ? Iconsax.heart_copy : Iconsax.heart_copy,
          size: dense ? 22 : 26,
          color: wished ? const Color(0xFFEC4C54) : const Color(0xFF89919C),
        ),
      ),
    );
  }

  Widget _buildCarouselDots() {
    final int galleryCount = product.gallery.length;
    if (galleryCount <= 1) return const SizedBox.shrink();
    final int count = galleryCount.clamp(2, 4).toInt();
    final double size = dense ? 6.0 : 8.0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(
        count,
        (index) => Container(
          width: size,
          height: size,
          margin: EdgeInsets.only(right: dense ? 4 : 6),
          decoration: BoxDecoration(
            color: index == 0
                ? const Color(0xFF404650)
                : const Color(0xFFBDC3CB),
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }

  Widget _buildVegBadge() {
    final bool isVeg = product.isVeg;
    final Color color = isVeg ? _vegGreen : _nonVegRed;
    final double side = dense ? 18.0 : 24.0;

    return Container(
      width: side,
      height: side,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color, width: 1.6),
      ),
      child: Center(
        child: isVeg
            ? Container(
                width: side * 0.42,
                height: side * 0.42,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              )
            : Icon(Iconsax.triangle_copy, size: side * 0.42, color: color),
      ),
    );
  }

  Widget _buildActionControl({
    required double btnWidth,
    required double btnHeight,
    required int qty,
    required bool isAdded,
    required bool soldOut,
    required bool compact,
  }) {
    if (soldOut) {
      return Container(
        width: btnWidth,
        height: btnHeight,
        decoration: BoxDecoration(
          color: Colors.grey[200],
          borderRadius: BorderRadius.circular(ProductCardMetrics.controlRadius),
          border: Border.all(color: Colors.grey[300]!, width: 0.6),
        ),
        alignment: Alignment.center,
        child: Text(
          'ADD',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(
            fontSize: compact ? 11.5 : (dense ? 12 : 14),
            fontWeight: FontWeight.w600,
            color: Colors.grey[400],
          ),
        ),
      );
    }

    if (isAdded) {
      return Container(
        key: ProductCard.stepperKey,
        width: btnWidth,
        height: btnHeight,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(ProductCardMetrics.controlRadius),
          border: Border.all(color: _orange, width: 0.6),
        ),
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(ProductCardMetrics.controlRadius),
                ),
                onTap: () {
                  HapticFeedback.selectionClick();
                  context.read<CartProvider>().decreaseQuantity(
                    product.id,
                    variantId: currentVariant?.id,
                  );
                },
                child: Center(
                  child: Text(
                    '−',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _orangeDark,
                      fontSize: compact ? 15 : 17,
                      fontWeight: FontWeight.w600,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ),
            Container(
              width: 1,
              height: compact ? 16 : (dense ? 20 : 24),
              color: const Color(0x330E9F18),
            ),
            Expanded(
              child: Center(
                child: Text(
                  '$qty',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: compact ? 12 : (dense ? 13 : 15),
                    fontWeight: FontWeight.w600,
                    color: _orangeDark,
                    height: 1,
                  ),
                ),
              ),
            ),
            Container(
              width: 1,
              height: compact ? 16 : (dense ? 20 : 24),
              color: const Color(0x330E9F18),
            ),
            Expanded(
              child: InkWell(
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(ProductCardMetrics.controlRadius),
                ),
                onTap: () {
                  HapticFeedback.selectionClick();
                  final bool ok = context.read<CartProvider>().increaseQuantity(
                    product.id,
                    variantId: currentVariant?.id,
                  );
                  if (!ok) {
                    _showStockLimitToast();
                  }
                },
                child: Center(
                  child: Text(
                    '+',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _orangeDark,
                      fontSize: compact ? 15 : 17,
                      fontWeight: FontWeight.w600,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (hasMultipleOptions) {
      return GestureDetector(
        key: ProductCard.addKey,
        onTap: () {
          HapticFeedback.lightImpact();
          _openVariantSheet();
        },
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: btnWidth,
          height: btnHeight,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(
              ProductCardMetrics.controlRadius,
            ),
            border: Border.all(color: _orange, width: 0.6),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(
              ProductCardMetrics.controlRadius - 1,
            ),
            child: Column(
              children: [
                Expanded(
                  flex: 3,
                  child: Center(
                    child: Text(
                      'ADD',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: compact ? 12 : (dense ? 13 : 15),
                        fontWeight: FontWeight.w600,
                        color: _orangeDark,
                        letterSpacing: compact ? -0.1 : -0.2,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Container(
                    width: double.infinity,
                    color: _peachOptionBg,
                    alignment: Alignment.center,
                    child: Text(
                      '${product.variants.length} options',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: compact ? 9 : (dense ? 9.5 : 11),
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF87909C),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      key: ProductCard.addKey,
      onTap: () {
        HapticFeedback.lightImpact();
        _quickAdd();
      },
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: btnWidth,
        height: btnHeight,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(ProductCardMetrics.controlRadius),
          border: Border.all(color: _orange, width: 0.6),
        ),
        alignment: Alignment.center,
        child: Text(
          'ADD',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(
            fontSize: compact ? 12 : (dense ? 13 : 15),
            fontWeight: FontWeight.w600,
            color: _orangeDark,
            letterSpacing: compact ? -0.1 : -0.2,
          ),
        ),
      ),
    );
  }

  void _quickAdd() {
    final cart = context.read<CartProvider>();
    final variant = currentVariant;
    final bool ok = cart.addToCart(
      product,
      variantId: variant?.id,
      variantName: variant?.label,
      variantPrice: variant?.price,
    );

    if (!ok) {
      _showStockLimitToast();
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '${product.name} added to cart',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          backgroundColor: _orange,
        ),
      );
  }

  Future<void> _openVariantSheet() async {
    final ProductVariant? chosen = await showVariantSheet(
      context,
      product,
      initialVariant: currentVariant,
    );

    if (chosen != null && mounted) {
      setState(() => _activeVariant = chosen);
    }
  }

  void _showStockLimitToast() {
    HapticFeedback.heavyImpact();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).cartStockLimit(product.stock),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Widget _buildMetadata(BuildContext context, double width) {
    final variant = currentVariant;
    final double price = variant?.price ?? product.price;
    final double mrp = variant?.mrp ?? product.originalPrice;
    final int discountPercent = variant != null && variant.mrp > variant.price
        ? variant.discountPercent
        : product.discountPercent;
    final bool hasDiscount = mrp > price;
    final String? unitPrice = widget.richMeta
        ? unitPriceLabel(variant?.label ?? product.unit, price)
        : null;
    final List<String> tags = widget.richMeta ? _metaTags() : const [];

    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 12, 4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (unitPrice != null) ...[
            Text(
              unitPrice,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: dense ? 11.5 : 13,
                fontWeight: FontWeight.w500,
                color: _unitPriceInk,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 2),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: RichText(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text: '₹',
                        style: GoogleFonts.poppins(
                          fontSize: (dense ? 15.5 : 19) * 0.72,
                          fontWeight: FontWeight.w500,
                          color: _inkPrimary.withValues(alpha: 0.72),
                        ),
                      ),
                      TextSpan(
                        text: _rupees(price),
                        style: GoogleFonts.poppins(
                          fontSize: dense ? 15.5 : 19,
                          fontWeight: FontWeight.w700,
                          color: _inkPrimary,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (hasDiscount) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: RichText(
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: '₹',
                          style: GoogleFonts.poppins(
                            fontSize: (dense ? 11 : 13) * 0.72,
                            color: _mrpMuted.withValues(alpha: 0.72),
                            decoration: TextDecoration.lineThrough,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        TextSpan(
                          text: _rupees(mrp),
                          style: GoogleFonts.poppins(
                            fontSize: dense ? 11 : 13,
                            color: _mrpMuted,
                            decoration: TextDecoration.lineThrough,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (hasDiscount) ...[
            const SizedBox(height: 2),
            Text(
              '$discountPercent% OFF on MRP',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: dense ? 12 : 15,
                fontWeight: FontWeight.w600,
                color: _discountBlue,
                letterSpacing: -0.3,
              ),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            product.name,
            maxLines: widget.richMeta ? 4 : 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: dense ? 13 : 16,
              fontWeight: FontWeight.w600,
              color: _inkPrimary,
              height: 1.28,
              letterSpacing: -0.3,
            ),
          ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [for (final tag in tags) _buildTagChip(tag, width - 6)],
            ),
          ],
          const SizedBox(height: 6),
          // Always drawn: a card with no star row reads as a broken card
          // rather than a fresh product, so an unrated row keeps the empty
          // stars and swaps the score for a "New" label.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.richMeta)
                  ...List.generate(
                    5,
                    (_) => Icon(
                      Icons.star_rounded,
                      size: dense ? 15 : 17,
                      color: product.rating > 0 ? _starYellow : _starEmpty,
                    ),
                  )
                else
                  ...List.generate(
                    5,
                    (index) => Icon(
                      Iconsax.star_copy,
                      size: dense ? 14 : 16,
                      color: (index + 1) <= product.rating
                          ? _starYellow
                          : (index + 0.5 <= product.rating
                                ? _starYellow.withValues(alpha: 0.5)
                                : _starEmpty),
                    ),
                  ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    product.rating > 0
                        ? product.rating.toStringAsFixed(1)
                        : AppLocalizations.of(context).productRatingNew,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: dense ? 11 : 13,
                      fontWeight: widget.richMeta
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: _inkSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                Iconsax.clock_copy,
                size: dense ? 14 : 16,
                color: _clockSlate,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  widget.richMeta ? 'Same-day' : 'Same-day delivery',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: dense ? 11 : 13,
                    fontWeight: FontWeight.w600,
                    color: _inkSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<String> _metaTags() {
    final out = <String>[];
    final seen = <String>{};
    void add(String raw) {
      final tag = raw.trim();
      if (tag.isEmpty || tag.length > 24) return;
      if (!seen.add(tag.toLowerCase())) return;
      out.add(tag);
    }

    for (final highlight in product.highlights) {
      add(highlight);
      if (out.length == 3) break;
    }
    if (out.isEmpty) {
      final category = product.category.trim();
      if (category.isNotEmpty &&
          category.toLowerCase() != 'grocery' &&
          category.length <= 18) {
        add(category);
      }
    }
    return out;
  }

  Widget _buildTagChip(String tag, double maxWidth) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth > 40 ? maxWidth : 40),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: _tagBg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: _tagBorder),
        ),
        child: Text(
          tag,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(
            fontSize: dense ? 10 : 12,
            fontWeight: FontWeight.w500,
            color: _tagInk,
            height: 1.2,
          ),
        ),
      ),
    );
  }

  String _rupees(double value) =>
      value.toStringAsFixed(value.truncateToDouble() == value ? 0 : 2);
}
