// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for product detail screen.

import 'package:material_ui/material_ui.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/services.dart';

import '../models/product.dart';
import '../models/review.dart';
import '../providers/cart_provider.dart';
import '../providers/product_provider.dart';
import '../providers/wishlist_provider.dart';
import '../services/analytics.dart';
import '../services/firebase_service.dart';
import '../utils/constants.dart';
import '../utils/description_sections.dart';
import '../utils/tokens.dart';
import '../utils/safe_state.dart';
import '../utils/format.dart';
import '../widgets/cart_action.dart';
import '../widgets/role_common.dart';
import '../widgets/product_hero.dart';
import '../widgets/gradient_app_bar.dart';
import '../widgets/edit_badge.dart';
import '../widgets/product_gallery.dart';
import '../widgets/product_card.dart';
import 'main_shell.dart';
import 'product_list_screen.dart';
import '../widgets/pressable.dart';

class ProductDetailScreen extends StatefulWidget {
  final String productId;

  const ProductDetailScreen({super.key, required this.productId});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late final Object _heroTag = ProductHero.tagFor(widget.productId);

  List<Review> _reviews = [];
  bool _isLoadingReviews = true;
  List<Map<String, dynamic>> _variants = [];
  bool _variantsFailed = false;
  bool _reviewsFailed = false;
  String? _selectedVariantId;
  bool _isSubscribedToStock = false;
  bool _isTogglingStockAlert = false;
  bool _isSubscribedToPriceDrop = false;
  bool _isTogglingPriceAlert = false;
  bool? _sellerVerified;
  double? _sellerRating;

  @override
  void initState() {
    super.initState();

    Analytics.log('product_view', {'product_id': widget.productId});
    _loadReviews();
    _loadVariants();
    _loadStockAlertState();
    _loadPriceAlertState();
    _loadSellerTrust();
  }

  Future<void> _loadSellerTrust() async {
    final product = context.read<ProductProvider>().getProductById(
      widget.productId,
    );
    if (product == null || product.sellerId.isEmpty) return;
    try {
      final row = await FirebaseService.client
          .from('stores')
          .select('is_approved, rating')
          .eq('owner_id', product.sellerId)
          .maybeSingle();
      if (!mounted || row == null) return;
      safeSetState(() {
        _sellerVerified = row['is_approved'] as bool? ?? false;
        _sellerRating = (row['rating'] as num?)?.toDouble();
      });
    } catch (e) {
      debugPrint('Loading seller details failed: $e');
    }
  }

  Future<void> _loadPriceAlertState() async {
    final uid = FirebaseService.client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final rows = await FirebaseService.client
          .from('price_alerts')
          .select('id')
          .eq('user_id', uid)
          .eq('product_id', widget.productId)
          .limit(1);
      if (mounted) {
        safeSetState(() => _isSubscribedToPriceDrop = rows.isNotEmpty);
      }
    } catch (e) {
      debugPrint('Loading price alert state failed: $e');
    }
  }

  Future<void> _togglePriceAlert() async {
    final l10n = AppLocalizations.of(context);
    final uid = FirebaseService.client.auth.currentUser?.id;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.productDetailPriceAlertSignIn,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
      return;
    }
    safeSetState(() => _isTogglingPriceAlert = true);
    try {
      if (_isSubscribedToPriceDrop) {
        await FirebaseService.client
            .from('price_alerts')
            .delete()
            .eq('user_id', uid)
            .eq('product_id', widget.productId);
      } else {
        await FirebaseService.client.from('price_alerts').insert({
          'user_id': uid,
          'product_id': widget.productId,
        });
      }
      if (mounted) {
        safeSetState(
          () => _isSubscribedToPriceDrop = !_isSubscribedToPriceDrop,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isSubscribedToPriceDrop
                  ? l10n.productDetailPriceAlertSaved
                  : l10n.productDetailPriceAlertRemoved,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.productDetailPriceAlertFailed,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      }
    } finally {
      if (mounted) safeSetState(() => _isTogglingPriceAlert = false);
    }
  }

  Future<void> _loadStockAlertState() async {
    final uid = FirebaseService.client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final rows = await FirebaseService.client
          .from('stock_alerts')
          .select('id')
          .eq('user_id', uid)
          .eq('product_id', widget.productId)
          .limit(1);
      if (mounted) {
        safeSetState(() => _isSubscribedToStock = rows.isNotEmpty);
      }
    } catch (e) {
      debugPrint('Loading stock alert state failed: $e');
    }
  }

  Future<void> _toggleStockAlert() async {
    final uid = FirebaseService.client.auth.currentUser?.id;
    if (uid == null) return;
    safeSetState(() => _isTogglingStockAlert = true);
    try {
      if (_isSubscribedToStock) {
        await FirebaseService.client
            .from('stock_alerts')
            .delete()
            .eq('user_id', uid)
            .eq('product_id', widget.productId);
      } else {
        await FirebaseService.client.from('stock_alerts').insert({
          'user_id': uid,
          'product_id': widget.productId,
        });
      }
      if (mounted) {
        safeSetState(() => _isSubscribedToStock = !_isSubscribedToStock);
      }
    } catch (_) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.productDetailNotifyFailed,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      }
    } finally {
      if (mounted) safeSetState(() => _isTogglingStockAlert = false);
    }
  }

  Future<void> _loadVariants() async {
    if (mounted) safeSetState(() => _variantsFailed = false);
    try {
      final rows = await FirebaseService.client
          .from('product_variants')
          .select()
          .eq('product_id', widget.productId)
          .eq('is_active', true)
          .order('price');
      if (mounted) {
        safeSetState(() {
          _variants = List<Map<String, dynamic>>.from(rows);
          if (_variants.isNotEmpty) {
            _selectedVariantId = _variants.first['id'] as String;
          }
        });
      }
    } catch (_) {
      if (mounted) safeSetState(() => _variantsFailed = true);
    }
  }

  Map<String, dynamic>? get _selectedVariant {
    if (_selectedVariantId == null) return null;
    for (final v in _variants) {
      if (v['id'] == _selectedVariantId) return v;
    }
    return null;
  }

  Future<void> _loadReviews() async {
    if (mounted) safeSetState(() => _reviewsFailed = false);
    try {
      final rows =
          (await FirebaseService.client
                  .from('reviews')
                  .select()
                  .eq('product_id', widget.productId)
                  .order('created_at', ascending: false))
              as List<Map<String, dynamic>>;
      safeSetState(() => _reviews = rows.map(Review.fromSupabaseRow).toList());
    } catch (_) {
      safeSetState(() => _reviewsFailed = true);
    }
    safeSetState(() => _isLoadingReviews = false);
  }

  @override
  Widget build(BuildContext context) {
    final productProvider = Provider.of<ProductProvider>(context);
    final cartProvider = Provider.of<CartProvider>(context);
    final wishlistProvider = Provider.of<WishlistProvider>(context);
    final product = productProvider.getProductById(widget.productId);
    final l10n = AppLocalizations.of(context);
    if (product == null) {
      return Scaffold(
        backgroundColor: AppConstants.backgroundColor,
        appBar: GradientAppBar(
          title: Text(
            l10n.productDetailTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          centerTitle: true,
        ),
        body: Center(
          child: productProvider.isLoading
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    l10n.productDetailUnavailable,
                    textAlign: TextAlign.center,
                  ),
                ),
        ),
      );
    }
    final isInCart = cartProvider.isInCart(product.id);
    final isWishlisted = wishlistProvider.isWishlisted(product.id);

    final price =
        (_selectedVariant?['price'] as num?)?.toDouble() ?? product.price;
    final was =
        _selectedVariant == null && product.originalPrice > product.price
        ? product.originalPrice
        : null;
    final store = product.storeName?.trim();
    final storeProducts = store == null || store.isEmpty
        ? 0
        : productProvider.allProducts
              .where((p) => p.sellerId == product.sellerId)
              .length;

    final parts = DescriptionParts.parse(product.description);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: AppConstants.backgroundColor,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AppConstants.backgroundColor,
        body: Column(
          children: [
            Container(
              color: AppConstants.backgroundColor,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: Row(
                    children: [
                      _HeaderIconButton(
                        icon: Iconsax.arrow_left_copy,
                        onTap: () => Navigator.maybePop(context),
                      ),
                      const Spacer(),
                      _HeaderIconButton(
                        icon: isWishlisted ? Iconsax.heart_copy : Iconsax.heart_copy,
                        color: isWishlisted
                            ? AppConstants.dangerColor
                            : AppConstants.textPrimaryColor,
                        onTap: () => wishlistProvider.toggle(product),
                      ),
                      const SizedBox(width: 12),
                      _HeaderIconButton(
                        icon: Iconsax.share_copy,
                        onTap: () => Share.share(
                          l10n.productDetailShare(
                            product.name,
                            formatRupees(price),
                            AppConstants.appName,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1, thickness: 1, color: Color(0xFFEBEBEB)),
            Expanded(
              child: Stack(
                children: [
                  SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (isEditing(context)) _adminBar(product),
                        _buildHeroImage(product),
                        Container(
                          width: double.infinity,
                          color: Colors.white,
                          padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                product.name,
                                style: const TextStyle(
                                  fontSize: 19,
                                  height: 1.2,
                                  fontWeight: FontWeight.w600,
                                  color: AppConstants.textPrimaryColor,
                                ),
                              ),

                              if (parts.summary.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  parts.summary,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    height: 1.45,
                                    color: AppConstants.textSecondaryColor,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 16),
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 10,
                                runSpacing: 8,
                                children: [
                                  Text(
                                    formatRupees(price),
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (was != null)
                                    Text(
                                      formatRupees(was),
                                      style: const TextStyle(
                                        fontSize: 17,
                                        color: AppConstants.textSecondaryColor,
                                        decoration: TextDecoration.lineThrough,
                                      ),
                                    ),
                                  if (was != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE8F5E9),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        l10n.productDetailSaved(
                                          formatRupees(was - price),
                                        ),
                                        maxLines: 1,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: AppConstants.successColor,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              TextButton.icon(
                                onPressed: _isTogglingPriceAlert
                                    ? null
                                    : _togglePriceAlert,
                                icon: Icon(
                                  _isSubscribedToPriceDrop
                                      ? Iconsax.notification_copy
                                      : Iconsax.notification_bing_copy,
                                  size: 18,
                                ),
                                label: Text(
                                  _isSubscribedToPriceDrop
                                      ? l10n.productDetailPriceAlertOn
                                      : l10n.productDetailPriceAlert,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (product.unit.trim().isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  product.unit,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: AppConstants.textSecondaryColor,
                                  ),
                                ),
                              ],
                              if (_variantsFailed) ...[
                                const SizedBox(height: 18),
                                RoleInlineError(
                                  message: l10n.productDetailOptionsFailed,
                                  onRetry: _loadVariants,
                                ),
                              ],
                              if (_variants.isNotEmpty) ...[
                                const SizedBox(height: 22),
                                Text(
                                  l10n.productDetailSelectOption,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 12,
                                  children: [
                                    for (final v in _variants)
                                      _OptionCard(
                                        label: v['name'] as String? ?? '',
                                        selected: v['id'] == _selectedVariantId,
                                        onTap: () => safeSetState(
                                          () => _selectedVariantId =
                                              v['id'] as String,
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (store != null && store.isNotEmpty)
                          _SectionCard(
                            title: l10n.productDetailStoreDetails,
                            child: Row(
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFF3E2),
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.button,
                                    ),
                                    border: Border.all(
                                      color: const Color(0xFFE4E4E4),
                                    ),
                                  ),
                                  child: const Icon(
                                    Iconsax.shop_copy,
                                    color: AppConstants.primaryColor,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        store,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        l10n.productDetailStoreProducts(
                                          storeProducts,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          color:
                                              AppConstants.textSecondaryColor,
                                        ),
                                      ),
                                      if (_sellerVerified == true ||
                                          (_sellerRating ?? 0) > 0)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 5,
                                          ),
                                          child: Row(
                                            children: [
                                              if (_sellerVerified == true) ...[
                                                const Icon(
                                                  Iconsax.verify_copy,
                                                  size: 15,
                                                  color: Color(0xFF1E9E6A),
                                                ),
                                                const SizedBox(width: 4),
                                                const Text(
                                                  'Platform approved',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: Color(0xFF1E9E6A),
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ],
                                              if ((_sellerRating ?? 0) > 0) ...[
                                                if (_sellerVerified == true)
                                                  const SizedBox(width: 10),
                                                const Icon(
                                                  Iconsax.star_1_copy,
                                                  size: 14,
                                                  color: Color(0xFFF2A516),
                                                ),
                                                const SizedBox(width: 3),
                                                Text(
                                                  _sellerRating!
                                                      .toStringAsFixed(1),
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Material(
                                  color: const Color(0xFFF7F4EF),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.button,
                                    ),
                                    side: const BorderSide(
                                      color: Color(0xFFE4E4E4),
                                    ),
                                  ),
                                  child: Pressable(
                                    child: InkWell(
                                      customBorder: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.button,
                                        ),
                                      ),
                                      onTap: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => ProductListScreen(
                                            title: store,
                                            sellerId: product.sellerId,
                                          ),
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 14,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              l10n.productDetailVisitStore,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            const Icon(
                                              Iconsax.arrow_right_3_copy,
                                              size: 22,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        Container(
                          margin: const EdgeInsets.only(top: 12),
                          color: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          child: Row(
                            children: [
                              Expanded(
                                child: _PolicyTile(
                                  icon: Iconsax.refresh_copy,
                                  label: l10n.productDetailReturnable,
                                ),
                              ),
                              const SizedBox(
                                height: 34,
                                child: VerticalDivider(
                                  width: 1,
                                  color: Color(0xFFE4E4E4),
                                ),
                              ),
                              Expanded(
                                child: _PolicyTile(
                                  icon: Iconsax.close_circle_copy,
                                  label: l10n.productDetailCancellable,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _ProductDetailsCard(
                          product: product,
                          parts: parts,
                          store: store,
                        ),
                        const SizedBox(height: 20),
                        _buildReviewsSection(),
                        const SizedBox(height: 20),
                        _buildSimilarProducts(productProvider, product),
                        const SizedBox(height: 120),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Container(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                12 + MediaQuery.of(context).padding.bottom,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFEBEBEB))),
              ),
              child: product.stock <= 0
                  ? SizedBox(
                      width: double.infinity,
                      height: AppControl.lg,
                      child: Pressable(
                        child: ElevatedButton(
                          onPressed: _isTogglingStockAlert
                              ? null
                              : _toggleStockAlert,
                          style: ElevatedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppRadius.button,
                              ),
                            ),
                          ),
                          child: Text(
                            _isSubscribedToStock
                                ? l10n.productDetailNotifyOn
                                : l10n.productDetailNotifyMe,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    )
                  : Row(
                      children: [
                        if (isInCart) ...[
                          CartAction(
                            product: product,
                            alwaysShowStepper: true,
                            outline: true,
                            height: AppControl.lg,
                            width: 128,
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: _BuyButton(
                            label: isInCart
                                ? l10n.productDetailGoToCart
                                : l10n.productDetailAddToCart,
                            icon: isInCart
                                ? Iconsax.arrow_right_3_copy
                                : Iconsax.shopping_bag_copy,
                            onTap: () {
                              if (isInCart) {
                                MainShell.goTo(context, MainShell.cart);
                              } else {
                                _addSelectedToCart(cartProvider, product);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void _addSelectedToCart(CartProvider cartProvider, Product product) {
    final variant = _selectedVariant;
    cartProvider.addToCart(
      product,
      variantId: variant?['id'] as String?,
      variantName: variant?['name'] as String?,
      variantPrice: (variant?['price'] as num?)?.toDouble(),
    );
  }

  Widget _buildReviewsSection() {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.productDetailReviews,
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppConstants.textPrimaryColor,
            ),
          ),
          const SizedBox(height: 12),
          if (_isLoadingReviews)
            const Center(child: CircularProgressIndicator())
          else if (_reviewsFailed)
            RoleInlineError(
              message: l10n.productDetailReviewsFailed,
              onRetry: _loadReviews,
            )
          else if (_reviews.isEmpty)
            Text(
              l10n.productDetailNoReviews,
              style: TextStyle(color: Colors.grey[600]),
            )
          else
            ..._reviews.map(
              (review) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppRadius.button),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ...List.generate(
                          5,
                          (i) => Icon(
                            i < review.rating
                                ? Iconsax.star_copy
                                : Iconsax.star_copy,
                            size: 14,
                            color: Colors.orange,
                          ),
                        ),
                      ],
                    ),
                    if (review.comment.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        review.comment,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSimilarProducts(
    ProductProvider productProvider,
    Product currentProduct,
  ) {
    final l10n = AppLocalizations.of(context);
    final similar = productProvider.allProducts
        .where(
          (p) =>
              p.category == currentProduct.category &&
              p.id != currentProduct.id,
        )
        .take(6)
        .toList();
    if (similar.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            l10n.productDetailSimilar,
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppConstants.textPrimaryColor,
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: ProductCardMetrics.cellHeight(148, dense: false),
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            itemCount: similar.length,
            itemBuilder: (context, i) {
              final product = similar[i];
              return SizedBox(
                width: 160,
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: GestureDetector(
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
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _placeholderHeroImage(Product product) {
    return Container(
      decoration: BoxDecoration(gradient: _getGradient(product.imageGradient)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            product.name.isNotEmpty ? product.name[0] : '?',
            style: TextStyle(
              fontSize: 44,
              color: Colors.white.withValues(alpha: 0.5),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            product.category,
            style: TextStyle(
              fontSize: 14,
              color: Colors.white.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _adminBar(Product product) {
    final l10n = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      color: const Color(0xFFFFF4DB),
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(
        children: [
          const Icon(Iconsax.edit_copy, size: 16, color: AppConstants.primaryColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.productDetailAdminOnSale,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Pressable(
            child: TextButton(
              onPressed: () => _hideProduct(product),
              child: Text(
                l10n.productDetailHideFromStore,
                style: const TextStyle(color: AppConstants.dangerColor),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _hideProduct(Product product) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          l10n.productDetailHideTitle(product.name),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        content: Text(l10n.productDetailHideBody),
        actions: [
          Pressable(
            child: TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                l10n.productDetailCancel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          Pressable(
            child: TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                l10n.productDetailHide,
                style: const TextStyle(color: AppConstants.dangerColor),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final products = context.read<ProductProvider>();
    try {
      await FirebaseService.client
          .from('products')
          .update({'is_active': false})
          .eq('id', product.id);
      await products.reload();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.productDetailHideFailed,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      }
    }
  }

  Widget _buildHeroImage(Product product) {
    return ProductGallery(
      key: ValueKey(product.id),
      urls: product.gallery,
      placeholder: _placeholderHeroImage(product),
      heroTag: _heroTag,
    );
  }

  Gradient _getGradient(String gradient) {
    switch (gradient) {
      case 'red':
        return const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEF5350), Color(0xFFC62828)],
        );
      case 'orange':
        return const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFA726), Color(0xFFEF6C00)],
        );
      case 'yellow':
        return const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFEE58), Color(0xFFF9A825)],
        );
      case 'brown':
        return const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFA1887F), Color(0xFF6D4C41)],
        );
      case 'white':
        return const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE0E0E0), Color(0xFFBDBDBD)],
        );
      default:
        return const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF66BB6A), Color(0xFF2E7D32)],
        );
    }
  }
}

class _HeaderIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color color;

  const _HeaderIconButton({
    required this.icon,
    required this.onTap,
    this.color = AppConstants.textPrimaryColor,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      child: Material(
        color: const Color(0xFFEFEFEF),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.button),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Icon(icon, size: 24, color: color),
          ),
        ),
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _OptionCard({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 96, maxWidth: 220),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFFF3E2) : Colors.white,
            borderRadius: BorderRadius.circular(AppRadius.button),
            border: Border.all(
              color: selected
                  ? AppConstants.primaryColor
                  : const Color(0xFFE4E4E4),
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _SectionCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _PolicyTile extends StatelessWidget {
  final IconData icon;
  final String label;

  const _PolicyTile({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 26, color: AppConstants.primaryColor),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}

class _BuyButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _BuyButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: AppControl.lg,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppConstants.primaryColor, Color(0xFF0B8A14)],
            ),
            borderRadius: BorderRadius.circular(AppRadius.button),
            boxShadow: [
              BoxShadow(
                color: AppConstants.primaryColor.withValues(alpha: 0.35),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(icon, size: 19, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductDetailsCard extends StatelessWidget {
  final Product product;
  final DescriptionParts parts;
  final String? store;

  const _ProductDetailsCard({
    required this.product,
    required this.parts,
    required this.store,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final brand = product.displayBrand;
    final unit = product.unit.trim();
    final seller = store != null && store!.isNotEmpty ? store : null;
    final diet = product.isFood
        ? (product.isVeg ? l10n.productDetailVeg : l10n.productDetailNonVeg)
        : null;

    final points = <String>[];
    for (final p in [...product.highlights, ...parts.bullets]) {
      if (!points.any((q) => q.toLowerCase() == p.toLowerCase())) {
        points.add(p);
      }
    }

    final topRows = <(String, String)>[
      if (brand != null) (l10n.productDetailBrand, brand),
      if (unit.isNotEmpty) (l10n.productDetailNetQuantity, unit),
      (l10n.productDetailCategory, product.category),
      if (diet != null) (l10n.productDetailDietType, diet),
    ];

    final specRows = <(String, String)>[...topRows];
    if (seller != null) specRows.add((l10n.productDetailSoldByLabel, seller));
    for (final row in parts.specs) {
      final taken = specRows.any(
        (r) => r.$1.toLowerCase() == row.$1.toLowerCase(),
      );
      if (!taken) specRows.add(row);
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.productDetailDetailsHeading,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          if (parts.nutrition.isNotEmpty)
            _DetailsSection(
              title: l10n.productDetailNutrition,
              initiallyOpen: true,
              child: _Lines(parts.nutrition),
            ),
          _DetailsSection(
            title: l10n.productDetailTopHighlights,
            initiallyOpen: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _KeyValueTable(topRows),
                if (points.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    l10n.productDetailAboutItem,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _SeeMoreBullets(points),
                ],
              ],
            ),
          ),
          _DetailsSection(
            title: l10n.productDetailProductSpecs,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (diet != null) ...[
                  _DietLine(veg: product.isVeg),
                  const SizedBox(height: 12),
                ],
                _KeyValueTable(specRows),
              ],
            ),
          ),
          if (parts.hasDetails)
            _DetailsSection(
              title: l10n.productDetailAdditionalDetails,
              child: _AdditionalDetails(parts),
            ),
          const _SectionDivider(),
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              l10n.productDetailImportantInfo,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
          ),
          if (parts.ingredients != null)
            _LabelledText(
              label: l10n.productDetailIngredients,
              text: parts.ingredients!,
            ),
          _LabelledText(
            label: l10n.productDetailLegalDisclaimer,
            text: l10n.productDetailLegalDisclaimerBody,
          ),
          if (parts.notes.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final note in parts.notes)
              Text(
                note,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: AppConstants.textSecondaryColor,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _SectionDivider extends StatelessWidget {
  const _SectionDivider();

  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, thickness: 1, color: Color(0xFFEBEBEB));
}

class _DetailsSection extends StatefulWidget {
  final String title;
  final Widget child;
  final bool initiallyOpen;

  const _DetailsSection({
    required this.title,
    required this.child,
    this.initiallyOpen = false,
  });

  @override
  State<_DetailsSection> createState() => _DetailsSectionState();
}

class _DetailsSectionState extends State<_DetailsSection> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionDivider(),
        InkWell(
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                AnimatedRotation(
                  turns: _open ? 0.5 : 0,
                  duration: const Duration(milliseconds: 220),
                  child: const Icon(
                    Iconsax.arrow_down_1_copy,
                    color: AppConstants.textSecondaryColor,
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _open
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: widget.child,
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _KeyValueTable extends StatelessWidget {
  final List<(String, String)> rows;

  const _KeyValueTable(this.rows);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < rows.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              border: i == rows.length - 1
                  ? null
                  : const Border(bottom: BorderSide(color: Color(0xFFEFEFEF))),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    rows[i].$1,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppConstants.textPrimaryColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: Text(
                    rows[i].$2,
                    style: const TextStyle(
                      fontSize: 14.5,
                      color: AppConstants.textSecondaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _SeeMoreBullets extends StatefulWidget {
  final List<String> points;

  const _SeeMoreBullets(this.points);

  @override
  State<_SeeMoreBullets> createState() => _SeeMoreBulletsState();
}

class _SeeMoreBulletsState extends State<_SeeMoreBullets> {
  static const _shown = 4;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final points = widget.points;
    final extra = points.length > _shown;
    final visible = _all || !extra ? points : points.take(_shown).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _Bullets(visible),
        ),
        if (extra)
          Pressable(
            child: TextButton(
              onPressed: () => setState(() => _all = !_all),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                foregroundColor: AppConstants.primaryColor,
              ),
              child: Text(
                _all ? l10n.productDetailSeeLess : l10n.productDetailSeeMore,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
      ],
    );
  }
}

class _Bullets extends StatelessWidget {
  final List<String> points;

  const _Bullets(this.points);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final point in points)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 8, right: 10, left: 2),
                  child: CircleAvatar(
                    radius: 2.5,
                    backgroundColor: AppConstants.textPrimaryColor,
                  ),
                ),
                Expanded(
                  child: Text(
                    point,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.5,
                      color: AppConstants.textPrimaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Lines extends StatelessWidget {
  final List<String> lines;

  const _Lines(this.lines);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              line,
              style: const TextStyle(fontSize: 15, height: 1.5),
            ),
          ),
      ],
    );
  }
}

class _DietLine extends StatelessWidget {
  final bool veg;

  const _DietLine({required this.veg});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final color = veg ? const Color(0xFF2E7D32) : const Color(0xFFB71C1C);
    return Row(
      children: [
        Container(
          width: 16,
          height: 16,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            border: Border.all(color: color, width: 1.5),
            borderRadius: BorderRadius.circular(2),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            veg
                ? l10n.productDetailVegProduct
                : l10n.productDetailNonVegProduct,
            style: const TextStyle(fontSize: 14.5),
          ),
        ),
      ],
    );
  }
}

class _AdditionalDetails extends StatelessWidget {
  final DescriptionParts parts;

  const _AdditionalDetails(this.parts);

  static const _body = TextStyle(
    fontSize: 15,
    height: 1.6,
    color: AppConstants.textSecondaryColor,
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final p in parts.paragraphs)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(p, style: _body),
          ),
        for (final section in parts.sections) ...[
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 4),
            child: Text(
              section.title,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          for (final p in section.paragraphs)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(p, style: _body),
            ),
          if (section.bullets.isNotEmpty) ...[
            _Bullets(section.bullets),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }
}

class _LabelledText extends StatelessWidget {
  final String label;
  final String text;

  const _LabelledText({required this.label, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
              color: AppConstants.textSecondaryColor,
            ),
          ),
        ],
      ),
    );
  }
}
