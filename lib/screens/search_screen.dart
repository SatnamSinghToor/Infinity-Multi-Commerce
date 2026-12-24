// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for search screen.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../providers/product_provider.dart';
import '../services/analytics.dart';
import '../services/search_history.dart';
import '../services/visual_search_service.dart';
import '../utils/constants.dart';
import '../utils/search_match.dart';
import '../utils/search_shelves.dart';
import '../widgets/app_network_image.dart';
import '../widgets/pressable.dart';
import '../widgets/product_card.dart';
import '../widgets/role_common.dart';
import '../widgets/voice_search_button.dart';
import '../widgets/voice_search_sheet.dart';
import 'main_shell.dart';
import 'product_detail_screen.dart';
import 'search_listing_screen.dart';

class SearchScreen extends StatefulWidget {
  final List<String> initialTerms;

  final ImageSource? photoSource;

  const SearchScreen({
    super.key,
    this.initialTerms = const [],
    this.photoSource,
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const _ink = Color(0xFF20252E);
  static const _headerLine = Color(0xFFF0E9DA);
  static const _seeAllBorder = Color(0xFFE4E8F2);
  static const _seeAllInk = Color(0xFF2B2D42);

  final _controller = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();

  String _query = '';

  bool _readingPhoto = false;

  bool _searching = false;
  bool _failed = false;
  List<Product> _results = [];
  int _total = 0;
  int _page = 0;
  bool _loadingMore = false;
  int _searchId = 0;

  Timer? _logSearch;
  Timer? _debounce;

  List<String> _terms = [];

  List<String> _history = const [];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    if (widget.initialTerms.isNotEmpty) {
      _terms = List.of(widget.initialTerms);
      _query = _terms.join(', ');
      _controller.text = _query;
      _scheduleSearch(immediate: true);
    }
    final source = widget.photoSource;
    if (source != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _photoSearch(source));
    }
    SearchHistory.load().then((terms) {
      if (mounted) setState(() => _history = terms);
    });
  }

  @override
  void dispose() {
    _logSearch?.cancel();
    _debounce?.cancel();
    _scroll.dispose();
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      );
  }

  String get _searchText {
    final text = _terms.isEmpty ? _query : _terms.join(' ');
    return text.trim();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 500) {
      _loadMore();
    }
  }

  void _scheduleSearch({bool immediate = false}) {
    _debounce?.cancel();
    if (_searchText.isEmpty) {
      _searchId++;
      setState(() {
        _results = [];
        _total = 0;
        _page = 0;
        _searching = false;
        _failed = false;
        _loadingMore = false;
      });
      return;
    }
    _debounce = Timer(
      immediate ? Duration.zero : const Duration(milliseconds: 350),
      () => _runSearch(1),
    );
  }

  Future<void> _runSearch(int page) async {
    final text = _searchText;
    if (text.isEmpty) return;
    final id = ++_searchId;
    if (page == 1) {
      setState(() {
        _searching = true;
        _failed = false;
        _results = [];
        _total = 0;
        _page = 0;
        _loadingMore = false;
      });
      if (_scroll.hasClients && _scroll.position.pixels > 0) {
        _scroll.jumpTo(0);
      }
    }
    try {
      final result = await context.read<ProductProvider>().searchProducts(
        text,
        page: page,
      );
      if (!mounted || id != _searchId) return;
      setState(() {
        _results = result.products;
        _total = result.total > result.products.length
            ? result.total
            : result.products.length;
        _page = 1;
        _searching = false;
      });
      _fillViewport();
    } catch (e) {
      debugPrint('Search failed: $e');
      if (!mounted || id != _searchId) return;
      setState(() {
        _failed = true;
        _searching = false;
      });
    }
  }

  void _fillViewport() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _searching || _loadingMore) return;
      if (_results.length >= _total) return;
      if (!_scroll.hasClients) return;
      if (_scroll.position.maxScrollExtent <= 0) {
        unawaited(_loadMore());
      }
    });
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _searching || _results.length >= _total) return;
    final id = _searchId;
    setState(() => _loadingMore = true);
    try {
      final result = await context.read<ProductProvider>().searchProducts(
        _searchText,
        page: _page + 1,
      );
      if (!mounted || id != _searchId) return;
      final seen = {for (final p in _results) p.id};
      final added = result.products.where((p) => seen.add(p.id)).toList();
      setState(() {
        _results.addAll(added);
        // The server can append fuzzy rows beyond the page size. Stop when a
        // page brings nothing new.
        _total = added.isEmpty ? _results.length : result.total;
        _page += 1;
      });
      if (added.isNotEmpty) _fillViewport();
    } catch (e) {
      debugPrint('Loading more search results failed: $e');
    }
    if (mounted && id == _searchId) {
      setState(() => _loadingMore = false);
    }
  }

  void _submitSearch() {
    _debounce?.cancel();
    _focus.unfocus();
    if (_searchText.isEmpty) {
      _focus.requestFocus();
      return;
    }
    _runSearch(1);
  }

  Future<void> _openVoiceSheet() async {
    FocusScope.of(context).unfocus();
    final result = await showVoiceSearchSheet(context);
    if (result == null || !mounted) return;
    if (result.photo) {
      await _photoSearch(result.photoSource!);
    } else {
      _setTerms(result.terms);
    }
  }

  Future<void> _photoSearch(ImageSource source) async {
    final l10n = AppLocalizations.of(context);
    final XFile? picked;
    try {
      picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1280,
        imageQuality: 85,
      );
    } catch (_) {
      _say(l10n.searchCameraFailed);
      return;
    }
    if (picked == null || !mounted) return;

    setState(() => _readingPhoto = true);
    final result = await VisualSearchService.termsFor(picked.path);
    if (!mounted) return;
    setState(() => _readingPhoto = false);

    if (result.unavailable) {
      _say(l10n.searchScannerFailed);
      return;
    }

    final provider = context.read<ProductProvider>();
    String? found;
    for (final term in result.terms) {
      final page = await provider.searchProducts(term, pageSize: 1);
      if (page.total > 0) {
        found = term;
        break;
      }
    }
    if (!mounted) return;
    if (found == null) {
      _say(l10n.searchNoMatch);
    } else {
      _setQuery(found);
    }
  }

  void _setTerms(List<String> terms) {
    final text = terms.join(', ');
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() {
      _terms = List.of(terms);
      _query = text;
    });
    _focus.unfocus();
    _scheduleSearch(immediate: true);
  }

  void _setQuery(String value) {
    _terms = [];
    _controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    setState(() => _query = value.trim());
    if (value.trim().isNotEmpty) _focus.unfocus();
    _scheduleSearch(immediate: true);
  }

  void _clearQuery() {
    _setQuery('');
    _focus.requestFocus();
  }

  void _noteSearch() {
    _logSearch?.cancel();
    final term = _searchText;
    if (term.length < 2) return;
    _logSearch = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      Analytics.log('search', {'term': term, 'results': _total});
      SearchHistory.add(term).then((saved) {
        if (mounted) setState(() => _history = saved);
      });
    });
  }

  Future<void> _clearHistory() async {
    await SearchHistory.clear();
    if (mounted) setState(() => _history = const []);
  }

  List<String> _suggestions(ProductProvider provider) {
    final seen = <String>{};
    final out = <String>[];
    void add(String? text) {
      final t = text?.trim() ?? '';
      if (t.isEmpty || !seen.add(t.toLowerCase())) return;
      out.add(t);
    }

    for (final c in provider.categories.skip(1)) {
      if (provider.allProducts.any((p) => provider.inCategoryGroup(p, c))) {
        add(c);
      }
    }
    for (final p in provider.allProducts) {
      add(p.displayBrand);
    }
    return out.take(10).toList();
  }

  List<String> _vocabulary(ProductProvider provider) {
    final out = <String>{};
    out.addAll(provider.categories.skip(1));
    for (final p in provider.allProducts) {
      final brand = p.displayBrand?.trim() ?? '';
      if (brand.isNotEmpty) out.add(brand);
      out.addAll(p.name.split(RegExp(r'\s+')).where((w) => w.length > 2));
    }
    return out.toList();
  }

  void _openProduct(Product product) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductDetailScreen(productId: product.id),
      ),
    );
  }

  void _openShelf(SearchShelfGroup group) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SearchListingScreen(
          query: _searchText,
          title: group.title,
          categoryId: group.categoryId,
          categoryName: group.categoryName,
          brand: group.brand,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();
    final suggestions = _suggestions(provider);
    final groups = groupSearchShelves(
      products: _results,
      query: _searchText,
      categoryIds: provider.categoryIds,
    );
    final hasQuery = _searchText.isNotEmpty;
    final cartCount = context.watch<CartProvider>().itemCount;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final showBottomBar =
        hasQuery && !_searching && _results.isNotEmpty && !keyboardOpen;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Stack(
          children: [
            Column(
              children: [
                _buildHeader(context),
                Expanded(
                  child: _buildBody(context, provider, suggestions, groups),
                ),
              ],
            ),
            if (showBottomBar)
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: SafeArea(top: false, child: _buildBottomBar(cartCount)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final topInset = MediaQuery.paddingOf(context).top;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF0F8ED), Color(0xFFF7FBF4), Color(0xFFFCFEFB)],
          stops: [0, 0.7, 1],
        ),
        border: Border(bottom: BorderSide(color: _headerLine)),
        boxShadow: [
          BoxShadow(
            color: Color(0x0D3A2E12),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      padding: EdgeInsets.only(top: topInset),
      child: SizedBox(
        height: 60,
        child: Row(
          children: [
            const SizedBox(width: 10),
            _HeaderCircleButton(
              icon: Iconsax.arrow_left_copy,
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onTap: () => Navigator.maybePop(context),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                autofocus:
                    widget.initialTerms.isEmpty && widget.photoSource == null,
                textInputAction: TextInputAction.search,
                onChanged: (value) {
                  setState(() {
                    _terms = [];
                    _query = value.trim();
                  });
                  _scheduleSearch();
                  _noteSearch();
                },
                onSubmitted: (_) => _submitSearch(),
                maxLines: 1,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: _ink,
                  height: 1.2,
                ),
                cursorColor: AppConstants.primaryColor,
                decoration: InputDecoration(
                  isDense: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 12,
                  ),
                  hintText: _readingPhoto
                      ? l10n.searchReading
                      : l10n.searchHint,
                  hintStyle: GoogleFonts.poppins(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF9A9DA5),
                  ),
                ),
              ),
            ),
            if (_query.isNotEmpty && !_readingPhoto)
              _HeaderIconButton(
                icon: Iconsax.close_circle_copy,
                tooltip: l10n.searchClear,
                onTap: _clearQuery,
              ),
            if (_readingPhoto)
              const Padding(
                padding: EdgeInsets.all(8),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else if (_query.isEmpty)
              _HeaderIconButton(
                icon: Iconsax.microphone_2_copy,
                tooltip: l10n.searchByVoiceOrPhoto,
                onTap: _openVoiceSheet,
              ),
            const SizedBox(width: 2),
            _HeaderCircleButton(
              icon: Iconsax.search_normal_1_copy,
              tooltip: l10n.homeSearchProducts,
              onTap: _submitSearch,
            ),
            const SizedBox(width: 10),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    ProductProvider provider,
    List<String> suggestions,
    List<SearchShelfGroup> groups,
  ) {
    final l10n = AppLocalizations.of(context);
    if (_searchText.isEmpty) {
      return _buildIdle(suggestions);
    }
    if (_searching && _results.isEmpty) {
      return _buildShelfSkeleton();
    }
    if (_failed) {
      return RoleError(
        title: l10n.homeLoadFailed,
        onRetry: () => _runSearch(1),
      );
    }
    if (_results.isEmpty) {
      return _buildNoResults(provider);
    }
    return _buildShelves(context, groups);
  }

  Widget _buildShelves(BuildContext context, List<SearchShelfGroup> groups) {
    final cartCount = context.watch<CartProvider>().itemCount;
    return RefreshIndicator(
      color: AppConstants.primaryColor,
      onRefresh: () => _runSearch(1),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final double cardWidth;
          if (width >= 700) {
            cardWidth = 132;
          } else {
            cardWidth = ((width - 48) / 3).clamp(102.0, 140.0).toDouble();
          }
          return ListView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(top: 10, bottom: cartCount > 0 ? 118 : 86),
            children: [
              for (var i = 0; i < groups.length; i++) ...[
                _buildShelf(context, groups[i], cardWidth),
                if (i < groups.length - 1) const SizedBox(height: 26),
              ],
              if (_loadingMore)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildShelf(
    BuildContext context,
    SearchShelfGroup group,
    double cardWidth,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Text(
            group.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: _ink,
              height: 1.16,
              letterSpacing: -0.5,
            ),
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          padding: const EdgeInsets.only(left: 10, right: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < group.products.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                SizedBox(
                  width: cardWidth,
                  child: ProductCard(
                    key: ValueKey(
                      'search-card-${group.key}-${group.products[i].id}',
                    ),
                    product: group.products[i],
                    dense: true,
                    richMeta: true,
                    onTap: () => _openProduct(group.products[i]),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        _buildSeeAllTile(context, group),
      ],
    );
  }

  Widget _buildSeeAllTile(BuildContext context, SearchShelfGroup group) {
    final l10n = AppLocalizations.of(context);
    final thumbs = <String>[];
    for (final product in group.products) {
      if (product.gallery.isEmpty) continue;
      thumbs.add(product.gallery.first);
      if (thumbs.length == 3) break;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Pressable(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _openShelf(group),
          child: Container(
            height: 58,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFFFFFF), Color(0xFFF7F9FE)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _seeAllBorder),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0A1C2532),
                  blurRadius: 10,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (thumbs.isNotEmpty) ...[
                  SizedBox(
                    width: 34 + (thumbs.length - 1) * 20.0,
                    height: 34,
                    child: Stack(
                      children: [
                        for (var i = 0; i < thumbs.length; i++)
                          Positioned(
                            left: i * 20.0,
                            child: Container(
                              width: 34,
                              height: 34,
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(color: _seeAllBorder),
                              ),
                              child: ClipOval(
                                child: AppNetworkImage(
                                  thumbs[i],
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      const SizedBox.shrink(),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Text(
                    l10n.searchSeeAll(group.title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: _seeAllInk,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Iconsax.arrow_right_3_copy,
                  size: 16,
                  color: _seeAllInk,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildShelfSkeleton() {
    const base = Color(0xFFF0F1F5);

    Widget card() => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 172,
          decoration: BoxDecoration(
            color: base,
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          height: 12,
          width: 68,
          decoration: BoxDecoration(
            color: base,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 16,
          width: 56,
          decoration: BoxDecoration(
            color: base,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 12,
          width: 96,
          decoration: BoxDecoration(
            color: base,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 12,
          width: 78,
          decoration: BoxDecoration(
            color: base,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ],
    );

    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 24),
      children: [
        for (var shelf = 0; shelf < 2; shelf++) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              height: 24,
              width: shelf == 0 ? 136 : 112,
              decoration: BoxDecoration(
                color: base,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = ((constraints.maxWidth - 20) / 3)
                  .clamp(96.0, 132.0)
                  .toDouble();
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    SizedBox(width: cardWidth, child: card()),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          Container(
            height: 56,
            decoration: BoxDecoration(
              color: const Color(0xFFF7F8FC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _seeAllBorder),
            ),
          ),
          if (shelf == 0) const SizedBox(height: 28),
        ],
      ],
    );
  }

  Widget _buildBottomBar(int cartCount) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (cartCount > 0)
          const Expanded(child: _SearchCartBar())
        else
          const Spacer(),
        if (cartCount > 0) const SizedBox(width: 10),
        VoiceSearchButton(
          onTap: _openVoiceSheet,
          fillColor: const Color(0xFFFFF4C2),
          strokeColor: const Color(0xFFF3E2A4),
        ),
      ],
    );
  }

  Widget _buildIdle(List<String> suggestions) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Iconsax.search_normal_1_copy,
              size: 70,
              color: Colors.grey[300],
            ),
            const SizedBox(height: 16),
            Text(
              l10n.searchIdleTitle,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.grey[600],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (_history.isNotEmpty) ...[
              const SizedBox(height: 24),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.searchRecent,
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: _ink,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(width: 10),
                  Pressable(
                    child: GestureDetector(
                      onTap: _clearHistory,
                      child: Text(
                        l10n.searchClearRecent,
                        maxLines: 1,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: AppConstants.primaryColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final term in _history)
                    ActionChip(
                      avatar: const Icon(Iconsax.clock_copy, size: 15),
                      label: Text(
                        term,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: _seeAllBorder),
                      onPressed: () => _setQuery(term),
                    ),
                ],
              ),
            ],
            if (suggestions.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(
                l10n.searchTrySearching,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: _ink,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final s in suggestions)
                    ActionChip(
                      label: Text(
                        s,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: _seeAllBorder),
                      onPressed: () => _setQuery(s),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildNoResults(ProductProvider provider) {
    final l10n = AppLocalizations.of(context);
    final nearest = nearestTerms(_query, _vocabulary(provider));
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Iconsax.search_normal_copy, size: 70, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              l10n.searchNoResultsTitle(_query),
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.grey[700],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            Text(
              l10n.searchNoResultsBody,
              style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey[600]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (nearest.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                l10n.searchDidYouMean,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final term in nearest)
                    ActionChip(
                      label: Text(
                        term,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      backgroundColor: AppConstants.primaryColor.withValues(
                        alpha: 0.08,
                      ),
                      labelStyle: const TextStyle(
                        color: AppConstants.primaryColor,
                      ),
                      onPressed: () => _setQuery(term),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HeaderCircleButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _HeaderCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: Pressable(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFF0E9D8)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0F3A2E12),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(icon, size: 20, color: const Color(0xFF20252E)),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 32,
            height: 40,
            child: Icon(icon, size: 20, color: const Color(0xFF6B7280)),
          ),
        ),
      ),
    );
  }
}

class _SearchCartBar extends StatelessWidget {
  const _SearchCartBar();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cart = context.watch<CartProvider>();
    final count = cart.itemCount;
    if (count == 0) return const SizedBox.shrink();

    final thumbs = <String>[];
    for (final item in cart.items) {
      final gallery = item.product.gallery;
      if (gallery.isEmpty) continue;
      if (!thumbs.contains(gallery.first)) thumbs.add(gallery.first);
      if (thumbs.length == 2) break;
    }

    return Pressable(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => MainShell.goTo(context, MainShell.cart),
        child: Container(
          height: 58,
          padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0E9F18), Color(0xFF12A71C)],
            ),
            borderRadius: BorderRadius.circular(29),
            boxShadow: [
              BoxShadow(
                color: AppConstants.primaryColor.withValues(alpha: 0.34),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              if (thumbs.isNotEmpty)
                _buildThumbStack(thumbs)
              else
                _buildCartBadge(),
              if (thumbs.isNotEmpty) const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.listingViewCart,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                        height: 1.15,
                      ),
                    ),
                    Text(
                      l10n.homeItemCount(count),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: Colors.white.withValues(alpha: 0.92),
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFFD65C00),
                ),
                child: const Icon(
                  Iconsax.arrow_right_3_copy,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThumbStack(List<String> urls) {
    const size = 38.0;
    const step = 24.0;
    return SizedBox(
      width: size + (urls.length - 1) * step,
      height: size,
      child: Stack(
        children: [
          for (var i = 0; i < urls.length; i++)
            Positioned(
              left: i * step,
              child: Container(
                width: size,
                height: size,
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.10),
                      blurRadius: 4,
                    ),
                  ],
                ),
                child: ClipOval(
                  child: AppNetworkImage(
                    urls[i],
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                      Iconsax.shopping_cart_copy,
                      size: 16,
                      color: Color(0xFF0E9F18),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCartBadge() {
    return Container(
      width: 38,
      height: 38,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: const Icon(
        Iconsax.shopping_cart_copy,
        size: 20,
        color: Color(0xFF0E9F18),
      ),
    );
  }
}
