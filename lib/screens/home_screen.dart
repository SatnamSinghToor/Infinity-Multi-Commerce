// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for home screen.

import 'dart:math' as math;

import 'package:infinity/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/auth_provider.dart';
import '../providers/delivery_eta_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/product_provider.dart';
import '../providers/wishlist_provider.dart';
import '../utils/constants.dart';
import '../widgets/app_network_image.dart';
import '../widgets/delivery_address_sheet.dart';
import '../widgets/edit_badge.dart';
import '../widgets/home_all_sections.dart';
import '../widgets/pressable.dart';
import '../widgets/product_card.dart';
import '../widgets/product_grid_skeleton.dart';
import '../widgets/voice_search_sheet.dart';
import 'auth/login_screen.dart';
import 'category_listing_screen.dart';
import 'main_shell.dart';
import 'notifications_screen.dart';
import 'product_detail_screen.dart';
import 'search_screen.dart';

/// The reference home is drawn on a 375 wide canvas, so a wider phone
/// scales every measurement of this screen by the same factor.
double _scale(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  return (width / 375).clamp(0.9, 1.25).toDouble();
}

TextStyle _style(
  double size,
  FontWeight weight,
  Color color, {
  double height = 1.2,
  double spacing = 0,
}) {
  return GoogleFonts.poppins(
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: spacing,
  );
}

String _rupees(double value) =>
    value.toStringAsFixed(value.truncateToDouble() == value ? 0 : 2);

const _ink = Color(0xFF1C1C1C);
const _pageBg = AppConstants.homePageBackground;
const _leafGreens = [Color(0xFF8FCB43), Color(0xFF3E8E2F)];

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _PromoSlide {
  final String kicker;
  final String titleTop;
  final String titleAccent;
  final String subtitle;
  final String image;

  /// Width and right inset of the cut-out picture, on the 375 canvas.
  final double imageWidth;
  final double imageInset;
  final String badgeTop;
  final String badgeMain;
  final String badgeBottom;

  /// Two title lines and a note, as the reference banner shows them.
  final List<(String, String, String)> features;
  final List<Color> colors;
  final bool leaves;

  const _PromoSlide({
    required this.kicker,
    required this.titleTop,
    required this.titleAccent,
    required this.subtitle,
    required this.image,
    required this.imageWidth,
    required this.imageInset,
    required this.badgeTop,
    required this.badgeMain,
    required this.badgeBottom,
    required this.features,
    required this.colors,
    this.leaves = false,
  });
}

// The home appliances slide sits in the middle, as in the reference.
const _promoSlideOrder = [1, 2, 0, 3, 4];

const _promoSlides = <_PromoSlide>[
  _PromoSlide(
    kicker: 'HOME APPLIANCES',
    titleTop: 'Make Your Home',
    titleAccent: 'Smarter & Better',
    subtitle: 'High quality appliances for every home & every need.',
    image: 'assets/home/appliances.png',
    imageWidth: 167,
    imageInset: 15,
    badgeTop: 'UP TO',
    badgeMain: '50%',
    badgeBottom: 'OFF',
    features: [
      ('Top', 'Brands', 'You Can Trust'),
      ('Best', 'Quality', 'Guaranteed'),
      ('Great', 'Offers', 'Everyday'),
    ],
    colors: [Color(0xFFF8F8EA), Color(0xFFF3F2E1), Color(0xFFE9F2CB)],
    leaves: true,
  ),
  _PromoSlide(
    kicker: 'FRESH PICKS',
    titleTop: 'Fresh Grocery at',
    titleAccent: 'Your Door',
    subtitle: 'Fruits, veggies and everyday staples in minutes.',
    image: 'assets/home/grocery_bag.png',
    imageWidth: 124,
    imageInset: 26,
    badgeTop: 'IN',
    badgeMain: '10',
    badgeBottom: 'MINUTES',
    features: [
      ('Farm', 'Fresh', 'Daily Stock'),
      ('Quality', 'Assured', '100% Genuine'),
      ('Best', 'Prices', 'Every Single Day'),
    ],
    colors: [Color(0xFFFFF7EC), Color(0xFFFFF0E0), Color(0xFFFFE4C9)],
  ),
  _PromoSlide(
    kicker: 'BEAUTY & CARE',
    titleTop: 'Glow Up Your',
    titleAccent: 'Everyday',
    subtitle: 'Top beauty, skincare and personal care picks.',
    image: 'assets/home/tile_beauty.png',
    imageWidth: 138,
    imageInset: 16,
    badgeTop: 'NEW',
    badgeMain: 'IN',
    badgeBottom: 'TOWN',
    features: [
      ('Top', 'Brands', 'You Can Trust'),
      ('100%', 'Genuine', 'No Fakes'),
      ('Great', 'Offers', 'Every Day'),
    ],
    colors: [Color(0xFFFFF4F4), Color(0xFFFFEAEE), Color(0xFFFFDAE2)],
  ),
  _PromoSlide(
    kicker: 'HAPPY KIDS',
    titleTop: 'Everything for',
    titleAccent: 'Your Little Ones',
    subtitle: 'Toys, games and baby care for every stage.',
    image: 'assets/home/tile_kids.png',
    imageWidth: 138,
    imageInset: 16,
    badgeTop: 'FREE',
    badgeMain: 'GIFT',
    badgeBottom: 'INSIDE',
    features: [
      ('Safe', 'Toys', 'Kids First'),
      ('Top', 'Brands', 'You Can Trust'),
      ('Great', 'Offers', 'Every Day'),
    ],
    colors: [Color(0xFFFFF7E8), Color(0xFFFFEFD4), Color(0xFFFFE3B4)],
  ),
  _PromoSlide(
    kicker: 'TRENDING GADGETS',
    titleTop: 'Smart Tech for',
    titleAccent: 'Every Day',
    subtitle: 'Latest gadgets and accessories at the best prices.',
    image: 'assets/home/tile_electronics.png',
    imageWidth: 138,
    imageInset: 16,
    badgeTop: 'UP TO',
    badgeMain: '40%',
    badgeBottom: 'OFF',
    features: [
      ('Top', 'Brands', 'You Can Trust'),
      ('Best', 'Prices', 'Price Match'),
      ('Great', 'Offers', 'Every Day'),
    ],
    colors: [Color(0xFFF3F6FB), Color(0xFFE9EFF8), Color(0xFFDCE6F5)],
  ),
];

class _HomeScreenState extends State<HomeScreen> {
  bool _quickMode = true;
  int _promoPage = 2;

  late final PageController _promoController = PageController(initialPage: 2);

  @override
  void dispose() {
    _promoController.dispose();
    super.dispose();
  }

  void _setMode(bool quick) {
    if (_quickMode == quick) return;
    setState(() => _quickMode = quick);
    final provider = context.read<ProductProvider>();
    provider.setBrand(null);
    if (quick) provider.setCategory('All');
  }

  void _openCategory(String name) {
    final provider = context.read<ProductProvider>();
    provider.setBrand(null);
    provider.setCategory(name);
  }

  Future<void> _openVoiceSearch(BuildContext context) async {
    final result = await showVoiceSearchSheet(context);
    if (result == null || !context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => result.photo
            ? SearchScreen(photoSource: result.photoSource)
            : SearchScreen(initialTerms: result.terms),
      ),
    );
  }

  String _searchHint(ProductProvider provider) {
    for (final product in provider.allProducts) {
      final name = product.name.trim();
      if (name.isEmpty) continue;
      return 'Search "$name"';
    }
    return 'Search "Spykar Loose Fit Men Black Jeans"';
  }

  @override
  Widget build(BuildContext context) {
    final productProvider = context.watch<ProductProvider>();
    final authProvider = context.watch<AuthProvider>();
    final eta = context.watch<DeliveryEtaProvider>();
    final selected = productProvider.selectedCategory;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        backgroundColor: _pageBg,
        floatingActionButton: Padding(
          padding: EdgeInsets.only(
            bottom: 84 + MediaQuery.of(context).padding.bottom,
          ),
          child: const EditModeSwitch(),
        ),
        body: RefreshIndicator(
          onRefresh: productProvider.reload,
          child: NotificationListener<ScrollNotification>(
            onNotification: (note) {
              if (selected != 'All' &&
                  note.metrics.pixels > note.metrics.maxScrollExtent - 500) {
                productProvider.loadMore();
              }
              return false;
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: _buildHeader(
                    context,
                    productProvider,
                    authProvider,
                    eta,
                  ),
                ),
                SliverToBoxAdapter(child: _buildBanners(context)),
                SliverToBoxAdapter(
                  child: _buildFavorites(context, productProvider),
                ),
                SliverToBoxAdapter(
                  child: _buildFreshBanner(context, productProvider),
                ),
                if (selected == 'All')
                  ...HomeAllSections.slivers(context)
                else
                  ..._categorySlivers(context, productProvider),
                if (selected == 'All' &&
                    productProvider.allProducts.isEmpty &&
                    !productProvider.isLoading)
                  SliverToBoxAdapter(
                    child: _buildEmpty(context, productProvider),
                  ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 140 + MediaQuery.of(context).padding.bottom,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Header
  // ---------------------------------------------------------------------------

  Widget _buildHeader(
    BuildContext context,
    ProductProvider products,
    AuthProvider auth,
    DeliveryEtaProvider eta,
  ) {
    final l10n = AppLocalizations.of(context);
    final s = _scale(context);
    final address = auth.address.trim();
    final ok = eta.status == DeliveryStatus.ok;
    final outOfRange = eta.status == DeliveryStatus.outOfRange;
    final big = ok
        ? (eta.label ?? '10 minutes')
        : outOfRange
        ? l10n.homeEtaOutOfRange
        : '10 minutes';
    final distanceLabel = eta.distanceLabel ?? '3.14 km away';

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFE7E987), Color(0xFFEFF2B0), Color(0xFFFAFAE6)],
          stops: [0, 0.55, 1],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(12, 17 * s, 12, 0),
              child: Column(
                children: [
                  _modeToggle(s),
                  SizedBox(height: 12 * s),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 3 * s),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.homeEtaDeliveryIn,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _style(
                                  9.6 * s,
                                  FontWeight.w500,
                                  const Color(0xFF1A1A1A),
                                  height: 1.25,
                                ),
                              ),
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      big,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: _style(
                                        (outOfRange ? 17 : 22.5) * s,
                                        FontWeight.w700,
                                        _ink,
                                        height: 1.1,
                                        spacing: -0.6,
                                      ),
                                    ),
                                  ),
                                  ...[
                                    SizedBox(width: 7 * s),
                                    Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 8 * s,
                                        vertical: 5 * s,
                                      ),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFB5B77D),
                                        borderRadius: BorderRadius.all(
                                          Radius.circular(999),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.directions_walk_rounded,
                                            size: 12 * s,
                                            color: _ink,
                                          ),
                                          SizedBox(width: 3 * s),
                                          Text(
                                            distanceLabel,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: _style(
                                              9.5 * s,
                                              FontWeight.w600,
                                              _ink,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 10 * s),
                        _bellButton(context, s),
                      ],
                    ),
                  ),
                  SizedBox(height: 1 * s),
                  Pressable(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => showDeliveryAddressSheet(context),
                      child: Padding(
                        padding: EdgeInsets.only(right: 46 * s),
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 3 * s),
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  address.isEmpty
                                      ? 'Tap to set your delivery address'
                                      : address,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: _style(
                                    9.3 * s,
                                    FontWeight.w500,
                                    const Color(0xFF4E4D22),
                                    height: 1.3,
                                  ),
                                ),
                              ),
                              SizedBox(width: 4 * s),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 12 * s,
                                color: const Color(0xFF4E4D22),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 13 * s),
                  _searchBar(context, products, s),
                ],
              ),
            ),
            SizedBox(height: 20 * s),
            _categoryTabs(context, products, s),
            SizedBox(height: 7 * s),
          ],
        ),
      ),
    );
  }

  Widget _modeToggle(double s) {
    Widget pill(String label, bool active, VoidCallback onTap) {
      return Expanded(
        child: Pressable(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 35 * s,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? Colors.white : const Color(0xFFC8C97A),
                borderRadius: const BorderRadius.all(Radius.circular(999)),
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _style(
                  15.5 * s,
                  FontWeight.w600,
                  active ? const Color(0xFF1B1B1B) : Colors.white,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 3 * s),
      child: Row(
        children: [
          pill('Quick', _quickMode, () => _setMode(true)),
          SizedBox(width: 9 * s),
          pill('eCommerce', !_quickMode, () => _setMode(false)),
        ],
      ),
    );
  }

  Widget _bellButton(BuildContext context, double s) {
    final unread = context.watch<NotificationProvider>().unreadCount;
    return Pressable(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => context.read<AuthProvider>().isLoggedIn
                ? const NotificationsScreen()
                : const LoginScreen(),
          ),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 30 * s,
              height: 30 * s,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Center(
                child: Icon(
                  Icons.notifications_none_rounded,
                  size: 15.5 * s,
                  color: _ink,
                ),
              ),
            ),
            if (unread > 0)
              Positioned(
                right: 1,
                top: 1,
                child: Container(
                  width: 8 * s,
                  height: 8 * s,
                  decoration: const BoxDecoration(
                    color: Color(0xFFE53935),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _searchBar(BuildContext context, ProductProvider provider, double s) {
    return Container(
      height: 34 * s,
      padding: EdgeInsets.only(left: 12 * s, right: 2 * s),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.all(Radius.circular(11 * s)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, size: 17 * s, color: _ink),
          SizedBox(width: 6 * s),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SearchScreen()),
              ),
              child: Text(
                _searchHint(provider),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _style(
                  11.2 * s,
                  FontWeight.w400,
                  const Color(0xFF4A4A4A),
                ),
              ),
            ),
          ),
          Container(width: 1, height: 15 * s, color: const Color(0xFFE2E2E2)),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _openVoiceSearch(context),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 10 * s),
              child: Icon(Icons.mic_rounded, size: 17 * s, color: _ink),
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryTabs(
    BuildContext context,
    ProductProvider provider,
    double s,
  ) {
    return SizedBox(
      height: 58 * s,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.only(right: 12 * s),
        itemCount: homeChips.length,
        separatorBuilder: (_, __) => SizedBox(width: 13 * s),
        itemBuilder: (context, index) {
          final chip = homeChips[index];
          final selected = provider.selectedCategory == chip.name;
          return Pressable(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _openCategory(chip.name),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 46 * s,
                    height: 22 * s,
                    child: Center(
                      child: Image.asset(
                        'assets/home/icon_${chip.name.toLowerCase()}.png',
                        width: 21 * s,
                        height: 21 * s,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) =>
                            Icon(chip.icon, size: 20 * s, color: chip.accent),
                      ),
                    ),
                  ),
                  SizedBox(height: 4.5 * s),
                  Text(
                    chip.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: _style(
                      10.3 * s,
                      FontWeight.w600,
                      const Color(0xFF1C1C1C),
                      height: 1.25,
                    ),
                  ),
                  SizedBox(height: 15.5 * s),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 2.2 * s,
                    width: selected ? 21.5 * s : 0,
                    decoration: BoxDecoration(
                      color: const Color(0xFF111111),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Banners
  // ---------------------------------------------------------------------------

  Widget _buildBanners(BuildContext context) {
    final s = _scale(context);
    return Column(
      children: [
        SizedBox(
          height: 116 * s,
          child: PageView.builder(
            controller: _promoController,
            itemCount: _promoSlides.length,
            onPageChanged: (page) => setState(() => _promoPage = page),
            itemBuilder: (context, index) =>
                _PromoCard(slide: _promoSlides[_promoSlideOrder[index]]),
          ),
        ),
        SizedBox(height: 1 * s),
        SizedBox(
          height: 15 * s,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_promoSlides.length, (index) {
              final active = index == _promoPage;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: EdgeInsets.symmetric(horizontal: 4 * s),
                height: active ? 5 * s : 4.5 * s,
                width: active ? 16 * s : 4.5 * s,
                decoration: BoxDecoration(
                  color: active
                      ? const Color(0xFF1E1E1E)
                      : const Color(0xFFD8DAD5),
                  borderRadius: const BorderRadius.all(Radius.circular(999)),
                ),
              );
            }),
          ),
        ),
        SizedBox(height: 17 * s),
      ],
    );
  }

  Widget _buildFavorites(BuildContext context, ProductProvider provider) {
    final s = _scale(context);
    const tints = [
      Color(0xFFEAF6F1),
      Color(0xFFEEF4FA),
      Color(0xFFFBEFEA),
      Color(0xFFEFF6EE),
      Color(0xFFF3EFF8),
      Color(0xFFFDF3E7),
      Color(0xFFEAF3FB),
      Color(0xFFF1F6EC),
    ];
    return Padding(
      padding: EdgeInsets.only(left: 9.6 * s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Find Your Favorites',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _style(
              16 * s,
              FontWeight.w600,
              const Color(0xFF1A1A1A),
              spacing: -0.2,
            ),
          ),
          SizedBox(height: 2 * s),
          Text(
            'Explore categories to find products you love.',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _style(11.7 * s, FontWeight.w400, const Color(0xFF4F4F4F)),
          ),
          SizedBox(height: 9 * s),
          SizedBox(
            height: 90 * s,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.only(right: 12 * s),
              itemCount: homeChips.length,
              separatorBuilder: (_, __) => SizedBox(width: 11 * s),
              itemBuilder: (context, index) {
                final chip = homeChips[index];
                return Pressable(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _openCategory(chip.name),
                    child: SizedBox(
                      width: 56.6 * s,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 56.6 * s,
                            height: 56.6 * s,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              color: tints[index % tints.length],
                              borderRadius: BorderRadius.all(
                                Radius.circular(11 * s),
                              ),
                            ),
                            padding: EdgeInsets.all(1.8 * s),
                            child: Image.asset(
                              'assets/home/tile_${chip.name.toLowerCase()}.png',
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => Icon(
                                chip.icon,
                                size: 28 * s,
                                color: chip.accent,
                              ),
                            ),
                          ),
                          SizedBox(height: 5 * s),
                          SizedBox(
                            height: 13 * s,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                chip.name,
                                maxLines: 1,
                                textAlign: TextAlign.center,
                                style: _style(
                                  9.7 * s,
                                  FontWeight.w600,
                                  const Color(0xFF1E1E1E),
                                  height: 1.2,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// The grocery strip runs edge to edge and the first product cards
  /// overlap its lower edge, as in the reference.
  Widget _buildFreshBanner(BuildContext context, ProductProvider provider) {
    final s = _scale(context);
    final height = 117 * s;
    final overlap = 20 * s;
    final source = provider.filteredProducts.isNotEmpty
        ? provider.filteredProducts
        : provider.allProducts;
    final picks = source.take(8).toList();
    return SizedBox(
      height: height + (picks.isEmpty ? 10 * s : 121 * s),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: height,
            child: _freshBanner(context, height, s),
          ),
          if (picks.isNotEmpty)
            Positioned(
              top: height - overlap,
              left: 0,
              right: 0,
              height: 141 * s,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: 8.5 * s),
                itemCount: picks.length,
                separatorBuilder: (_, __) => SizedBox(width: 7.5 * s),
                itemBuilder: (context, index) => _QuickPickCard(
                  product: picks[index],
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          ProductDetailScreen(productId: picks[index].id),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _freshBanner(BuildContext context, double height, double s) {
    return Pressable(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => MainShell.goTo(context, MainShell.categories),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFF3E7), Color(0xFFFFECDA)],
            ),
          ),
          child: Stack(
            children: [
              const Positioned.fill(
                child: CustomPaint(painter: _FreshWavePainter()),
              ),
              Positioned(
                right: 84 * s,
                top: 12 * s,
                width: 112 * s,
                height: 86 * s,
                child: Image.asset(
                  'assets/home/grocery_bag.png',
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.shopping_bag_rounded,
                    size: 54,
                    color: Color(0xFFE5641A),
                  ),
                ),
              ),
              Positioned(
                left: 64 * s,
                top: 9 * s,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Fresh',
                      maxLines: 1,
                      style: _style(
                        23.5 * s,
                        FontWeight.w700,
                        const Color(0xFF1E1E1E),
                        height: 0.95,
                        spacing: -1.2,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Grocery',
                          maxLines: 1,
                          style: _style(
                            23.5 * s,
                            FontWeight.w700,
                            const Color(0xFFF28A1F),
                            height: 0.95,
                            spacing: -1.2,
                          ),
                        ),
                        SizedBox(width: 2 * s),
                        _Leaf(
                          width: 4.6 * s,
                          height: 6 * s,
                          turn: 0.6,
                          colors: const [Color(0xFFF6A04A)],
                        ),
                      ],
                    ),
                    SizedBox(height: 2 * s),
                    Text(
                      'Farm Fresh • Quality Assured • Delivered with Care',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _style(
                        3.9 * s,
                        FontWeight.w600,
                        const Color(0xFF4A3A2E),
                      ),
                    ),
                    SizedBox(height: 5 * s),
                    Container(
                      height: 9.5 * s,
                      padding: EdgeInsets.symmetric(horizontal: 4.5 * s),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF6A04A),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _Leaf(
                            width: 3.2 * s,
                            height: 4.4 * s,
                            turn: -0.5,
                            colors: const [Color(0xFFD96A12)],
                          ),
                          SizedBox(width: 2.2 * s),
                          Text(
                            'Freshness you can trust, every day!',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _style(4 * s, FontWeight.w600, Colors.white),
                          ),
                          SizedBox(width: 2.2 * s),
                          _Leaf(
                            width: 3.2 * s,
                            height: 4.4 * s,
                            turn: 0.5,
                            colors: const [Color(0xFFD96A12)],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Product feed
  // ---------------------------------------------------------------------------

  List<Widget> _categorySlivers(
    BuildContext context,
    ProductProvider provider,
  ) {
    final category = provider.selectedCategory;
    final fallback = provider.allProducts
        .where((p) => provider.inCategoryGroup(p, category))
        .toList();
    final products = provider.filteredProducts.isNotEmpty
        ? provider.filteredProducts
        : fallback;

    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 12, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  category,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppConstants.textPrimaryColor,
                  ),
                ),
              ),
              Pressable(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CategoryListingScreen(
                        title: category,
                        initialCategory: category,
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Text(
                      'See all',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppConstants.primaryColor,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      if (provider.listingLoading && products.isEmpty)
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: 4),
            child: ProductGridSkeleton(itemCount: 4),
          ),
        )
      else if (products.isEmpty)
        SliverToBoxAdapter(child: _buildEmpty(context, provider))
      else
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          sliver: SliverLayoutBuilder(
            builder: (context, constraints) => SliverGrid(
              gridDelegate: ProductCardMetrics.delegate(
                width: constraints.crossAxisExtent,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) => ProductCard(
                  product: products[index],
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          ProductDetailScreen(productId: products[index].id),
                    ),
                  ),
                ),
                childCount: products.length,
              ),
            ),
          ),
        ),
    ];
  }

  Widget _buildEmpty(BuildContext context, ProductProvider provider) {
    final l10n = AppLocalizations.of(context);
    if (provider.isLoading || provider.listingLoading) {
      return const Padding(
        padding: EdgeInsets.only(top: 8),
        child: ProductGridSkeleton(itemCount: 4),
      );
    }
    final failed = provider.loadFailed || provider.listingFailed;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
      child: Column(
        children: [
          Icon(
            failed ? Icons.wifi_off_rounded : Icons.inventory_2_outlined,
            size: 48,
            color: const Color(0xFFC7CEC8),
          ),
          const SizedBox(height: 10),
          Text(
            failed ? l10n.homeLoadFailed : l10n.homeNoProducts,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF5B645E),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            failed ? l10n.homeLoadFailedBody : l10n.homeNoProductsBody,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppConstants.textSecondaryColor,
            ),
          ),
          if (failed) ...[
            const SizedBox(height: 12),
            Pressable(
              child: OutlinedButton(
                onPressed: provider.reload,
                child: Text(
                  l10n.homeRetry,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FreshWavePainter extends CustomPainter {
  const _FreshWavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final orange = Path()
      ..moveTo(0, h * 0.56)
      ..cubicTo(w * 0.18, h * 0.68, w * 0.40, h * 0.66, w * 0.56, h * 0.49)
      ..cubicTo(w * 0.72, h * 0.33, w * 0.86, h * 0.31, w, h * 0.315)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      orange,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF9B36C), Color(0xFFF5A254)],
        ).createShader(Rect.fromLTWH(0, h * 0.3, w, h * 0.7)),
    );
    final crest = Path()
      ..moveTo(w * 0.42, h * 0.58)
      ..cubicTo(w * 0.60, h * 0.40, w * 0.80, h * 0.25, w, h * 0.235)
      ..lineTo(w, h * 0.315)
      ..cubicTo(w * 0.86, h * 0.31, w * 0.72, h * 0.33, w * 0.56, h * 0.48)
      ..cubicTo(w * 0.50, h * 0.54, w * 0.46, h * 0.57, w * 0.42, h * 0.58)
      ..close();
    canvas.drawPath(
      crest,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFFFDE9D0), Color(0xFFFACD9C)],
        ).createShader(Rect.fromLTWH(0, h * 0.2, w, h * 0.45)),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Leaf extends StatelessWidget {
  final double width;
  final double height;
  final double turn;
  final List<Color> colors;

  const _Leaf({
    required this.width,
    required this.height,
    required this.turn,
    this.colors = _leafGreens,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _LeafPainter(turn: turn, colors: colors),
      ),
    );
  }
}

class _LeafPainter extends CustomPainter {
  final double turn;
  final List<Color> colors;

  const _LeafPainter({required this.turn, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(turn);
    final w = size.width;
    final h = size.height;
    final shape = Path()
      ..moveTo(0, h / 2)
      ..quadraticBezierTo(-w * 0.62, h * 0.04, 0, -h / 2)
      ..quadraticBezierTo(w * 0.62, h * 0.04, 0, h / 2)
      ..close();
    final leafPaint = Paint();
    if (colors.length >= 2) {
      leafPaint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
      ).createShader(Rect.fromCenter(center: Offset.zero, width: w, height: h));
    } else {
      leafPaint.color = colors.first;
    }
    canvas.drawPath(shape, leafPaint);
    canvas.drawLine(
      Offset(0, h * 0.36),
      Offset(0, -h * 0.34),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.45)
        ..strokeWidth = math.max(0.5, w * 0.045)
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LeafPainter oldDelegate) =>
      oldDelegate.turn != turn || oldDelegate.colors != colors;
}

class _PromoCard extends StatelessWidget {
  final _PromoSlide slide;

  const _PromoCard({required this.slide});

  @override
  Widget build(BuildContext context) {
    final s = _scale(context);
    const green = Color(0xFF3D7A22);
    const dark = Color(0xFF1F1F1F);
    final title = _style(
      17.5 * s,
      FontWeight.w700,
      dark,
      height: 0.98,
      spacing: -0.3,
    );
    return Pressable(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => MainShell.goTo(context, MainShell.categories),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: slide.colors,
              stops: const [0, 0.55, 1],
            ),
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              final h = box.maxHeight;
              return Stack(
                children: [
                  Positioned(
                    right: -14 * s,
                    bottom: -h * 0.17,
                    child: Container(
                      width: box.maxWidth * 0.62,
                      height: h * 0.42,
                      decoration: const BoxDecoration(
                        color: Color(0xB3FFFFFF),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Positioned(
                    right: slide.imageInset * s,
                    top: 4 * s,
                    bottom: 5 * s,
                    width: slide.imageWidth * s,
                    child: Image.asset(
                      slide.image,
                      fit: BoxFit.contain,
                      alignment: Alignment.centerRight,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                  if (slide.leaves) ...[
                    Positioned(
                      left: -7 * s,
                      bottom: -9 * s,
                      child: _Leaf(width: 30 * s, height: 36 * s, turn: -0.55),
                    ),
                    Positioned(
                      left: 5 * s,
                      bottom: -12 * s,
                      child: _Leaf(width: 22 * s, height: 26 * s, turn: -1.25),
                    ),
                    Positioned(
                      right: -9 * s,
                      top: h * 0.56,
                      child: _Leaf(width: 30 * s, height: 34 * s, turn: 0.7),
                    ),
                    Positioned(
                      right: 2 * s,
                      top: 1 * s,
                      child: _Leaf(width: 12 * s, height: 14 * s, turn: 0.85),
                    ),
                  ],
                  Positioned(
                    right: 12 * s,
                    top: 8 * s,
                    child: Container(
                      width: 37 * s,
                      height: 37 * s,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: Color(0xFFCBD98F),
                        shape: BoxShape.circle,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            slide.badgeTop,
                            maxLines: 1,
                            style: _style(
                              4.2 * s,
                              FontWeight.w600,
                              green,
                              height: 1.1,
                            ),
                          ),
                          Text(
                            slide.badgeMain,
                            maxLines: 1,
                            style: _style(
                              10.8 * s,
                              FontWeight.w800,
                              const Color(0xFF1F5B1A),
                              height: 1.0,
                            ),
                          ),
                          Text(
                            slide.badgeBottom,
                            maxLines: 1,
                            style: _style(
                              4.2 * s,
                              FontWeight.w600,
                              green,
                              height: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16.5 * s,
                    right: 158 * s,
                    top: 9.5 * s,
                    bottom: 5 * s,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 9.5 * s,
                          padding: EdgeInsets.symmetric(horizontal: 4.5 * s),
                          decoration: const BoxDecoration(
                            color: green,
                            borderRadius: BorderRadius.all(
                              Radius.circular(999),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.home_rounded,
                                size: 5.5 * s,
                                color: Colors.white,
                              ),
                              SizedBox(width: 2 * s),
                              Text(
                                slide.kicker,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _style(
                                  6.2 * s,
                                  FontWeight.w700,
                                  Colors.white,
                                  spacing: 0.25,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 5 * s),
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '${slide.titleTop}\n',
                                style: title,
                              ),
                              TextSpan(
                                text: slide.titleAccent,
                                style: title.copyWith(color: green),
                              ),
                              WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Padding(
                                  padding: EdgeInsets.only(left: 3 * s),
                                  child: _Leaf(
                                    width: 9 * s,
                                    height: 11 * s,
                                    turn: -0.6,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          maxLines: 2,
                        ),
                        SizedBox(height: 3 * s),
                        Text(
                          slide.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: _style(
                            6.3 * s,
                            FontWeight.w500,
                            const Color(0xFF2B2B2B),
                            height: 1.0,
                          ),
                        ),
                        SizedBox(height: 4.5 * s),
                        SizedBox(
                          width: 152 * s,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final (index, feature)
                                  in slide.features.indexed)
                                Expanded(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        index == 1
                                            ? Iconsax.shield_tick_copy
                                            : Iconsax.verify_copy,
                                        size: 10 * s,
                                        color: const Color(0xFF6F9B40),
                                      ),
                                      SizedBox(width: 3.5 * s),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${feature.$1}\n${feature.$2}',
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: _style(
                                                5.6 * s,
                                                FontWeight.w600,
                                                dark,
                                                height: 1.05,
                                              ),
                                            ),
                                            Text(
                                              feature.$3,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: _style(
                                                4.6 * s,
                                                FontWeight.w500,
                                                const Color(0xFF6B6B6B),
                                                height: 1.15,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            Container(
                              height: 12 * s,
                              padding: EdgeInsets.only(
                                left: 6 * s,
                                right: 1.5 * s,
                              ),
                              decoration: const BoxDecoration(
                                color: green,
                                borderRadius: BorderRadius.all(
                                  Radius.circular(999),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Shop Now',
                                    maxLines: 1,
                                    style: _style(
                                      6.0 * s,
                                      FontWeight.w700,
                                      Colors.white,
                                    ),
                                  ),
                                  SizedBox(width: 3 * s),
                                  Container(
                                    width: 9 * s,
                                    height: 9 * s,
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 6 * s,
                                      color: green,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(width: 12 * s),
                            Icon(
                              Iconsax.truck_copy,
                              size: 11 * s,
                              color: green,
                            ),
                            SizedBox(width: 3 * s),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Fast & Safe',
                                  maxLines: 1,
                                  style: _style(
                                    5.2 * s,
                                    FontWeight.w600,
                                    dark,
                                    height: 1.15,
                                  ),
                                ),
                                Text(
                                  'Delivery',
                                  maxLines: 1,
                                  style: _style(
                                    5.2 * s,
                                    FontWeight.w600,
                                    dark,
                                    height: 1.15,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// One compact product card of the row under the grocery strip.
class _QuickPickCard extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;

  const _QuickPickCard({required this.product, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = _scale(context);
    final wishlist = context.watch<WishlistProvider>();
    final wished = wishlist.isWishlisted(product.id);
    final url = product.imageUrl ?? '';
    return Pressable(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 108 * s,
          padding: EdgeInsets.all(5 * s),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.all(Radius.circular(13 * s)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  Container(
                    height: 82 * s,
                    alignment: Alignment.center,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F6F8),
                      borderRadius: BorderRadius.all(Radius.circular(9 * s)),
                    ),
                    child: url.isEmpty
                        ? Text(
                            product.name.isNotEmpty ? product.name[0] : '?',
                            maxLines: 1,
                            style: _style(
                              28 * s,
                              FontWeight.w600,
                              Colors.grey.withValues(alpha: 0.5),
                            ),
                          )
                        : AppNetworkImage(
                            url,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => Text(
                              product.name.isNotEmpty ? product.name[0] : '?',
                              maxLines: 1,
                              style: _style(
                                28 * s,
                                FontWeight.w600,
                                Colors.grey.withValues(alpha: 0.35),
                              ),
                            ),
                          ),
                  ),
                  Positioned(
                    right: 5 * s,
                    top: 5 * s,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => wishlist.toggle(product),
                      child: Padding(
                        padding: EdgeInsets.all(2 * s),
                        child: Icon(
                          wished ? Iconsax.heart : Iconsax.heart_copy,
                          size: 15 * s,
                          color: wished
                              ? AppConstants.primaryColor
                              : const Color(0xFF3F3F3F),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 5 * s),
              Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _style(
                  10 * s,
                  FontWeight.w600,
                  const Color(0xFF1A1A1A),
                  height: 1.2,
                ),
              ),
              const Spacer(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '₹',
                    maxLines: 1,
                    style: _style(
                      10.5 * s,
                      FontWeight.w700,
                      const Color(0xFF111111),
                      height: 1.2,
                    ),
                  ),
                  SizedBox(width: 1 * s),
                  Text(
                    _rupees(product.price),
                    maxLines: 1,
                    style: _style(
                      13 * s,
                      FontWeight.w700,
                      const Color(0xFF111111),
                      height: 1.2,
                    ),
                  ),
                  if (product.originalPrice > product.price) ...[
                    SizedBox(width: 4 * s),
                    Text(
                      '₹${_rupees(product.originalPrice)}',
                      maxLines: 1,
                      style:
                          _style(
                            9 * s,
                            FontWeight.w500,
                            const Color(0xFF9A9A9A),
                            height: 1.2,
                          ).merge(
                            const TextStyle(
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
