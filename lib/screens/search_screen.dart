// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for search screen.

import 'dart:async';

import 'package:infinity/l10n/app_localizations.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/product_provider.dart';
import '../services/analytics.dart';
import '../services/search_history.dart';
import '../services/visual_search_service.dart';
import '../utils/constants.dart';
import '../utils/search_match.dart';
import '../widgets/voice_search_sheet.dart';
import '../widgets/gradient_app_bar.dart';
import '../widgets/listing_common.dart';
import '../widgets/product_card.dart';
import '../widgets/product_grid_skeleton.dart';
import '../widgets/role_common.dart';
import '../widgets/search_browse_rails.dart';
import '../widgets/voice_search_button.dart';
import 'product_detail_screen.dart';
import '../widgets/pressable.dart';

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
  static const Color _creamTop = Color(0xFFFDF8EA);
  static const Color _creamBottom = Color(0xFFFBF1DC);
  static const Color _hairLine = Color(0xFFF0E7D3);

  final _controller = TextEditingController();
  final _scroll = ScrollController();

  String _query = '';

  /// False while the screen shows the browse rails, true once the keyboard
  /// and the text field are in use.
  bool _fieldMode = false;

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
      _fieldMode = true;
      _scheduleSearch(immediate: true);
    }
    final source = widget.photoSource;
    if (source != null) {
      _fieldMode = true;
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
      setState(() {
        _results = [];
        _total = 0;
        _page = 0;
        _searching = false;
        _failed = false;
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
      });
    }
    try {
      final result = await context.read<ProductProvider>().searchProducts(
        text,
        page: page,
      );
      if (!mounted || id != _searchId) return;
      setState(() {
        _results = result.products;
        _total = result.total;
        _page = 1;
        _searching = false;
      });
    } catch (e) {
      debugPrint('Search failed: $e');
      if (!mounted || id != _searchId) return;
      setState(() {
        _failed = true;
        _searching = false;
      });
    }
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
    } catch (e) {
      debugPrint('Loading more search results failed: $e');
    }
    if (mounted && id == _searchId) {
      setState(() => _loadingMore = false);
    }
  }

  Future<void> _openVoiceSheet() async {
    FocusScope.of(context).unfocus();
    final result = await showVoiceSearchSheet(context);
    if (result == null || !mounted) return;
    setState(() => _fieldMode = true);
    if (result.photo) {
      await _photoSearch(result.photoSource!);
    } else {
      _setTerms(result.terms);
    }
  }

  void _enterField() {
    FocusScope.of(context).unfocus();
    setState(() => _fieldMode = true);
  }

  /// Leaves the text field, or clears it first when something is typed.
  void _backFromSearch() {
    if (_searchText.isNotEmpty) {
      _setQuery('');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _fieldMode = false);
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
    _scheduleSearch(immediate: true);
  }

  void _setQuery(String value) {
    _terms = [];
    _controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    setState(() => _query = value.trim());
    _scheduleSearch(immediate: true);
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();

    if (!_fieldMode) return _buildBrowse(context);

    final suggestions = _suggestions(provider);

    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      appBar: GradientAppBar(
        leading: Pressable(
          child: IconButton(
            icon: const Icon(
              Iconsax.arrow_left_copy,
              size: 24,
              color: AppConstants.textPrimaryColor,
            ),
            onPressed: _backFromSearch,
          ),
        ),
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: (value) {
            setState(() {
              _terms = [];
              _query = value.trim();
            });
            _scheduleSearch();
            _noteSearch();
          },
          decoration: InputDecoration(
            hintText: _readingPhoto
                ? AppLocalizations.of(context).searchReading
                : AppLocalizations.of(context).searchHint,
            hintStyle: TextStyle(color: Colors.grey[600]),
            prefixIcon: Icon(
              Iconsax.search_normal_1_copy,
              color: Colors.grey[700],
            ),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_query.isNotEmpty)
                  Pressable(
                    child: IconButton(
                      icon: Icon(
                        Iconsax.close_circle_copy,
                        color: Colors.grey[700],
                      ),
                      tooltip: AppLocalizations.of(context).searchClear,
                      onPressed: () => _setQuery(''),
                    ),
                  ),
                _readingPhoto
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : Pressable(
                        child: IconButton(
                          icon: const Icon(
                            Iconsax.microphone_2_copy,
                            color: Color(0xFF757575),
                          ),
                          tooltip: AppLocalizations.of(context)
                              .searchByVoiceOrPhoto,
                          onPressed: _openVoiceSheet,
                        ),
                      ),
              ],
            ),
            border: InputBorder.none,
            filled: false,
          ),
          style: const TextStyle(color: AppConstants.textPrimaryColor),
        ),
      ),
      body: _query.isEmpty
          ? _buildIdle(suggestions)
          : _searching && _results.isEmpty
          ? SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: const ProductGridSkeleton(itemCount: 4),
            )
          : _failed
          ? RoleError(
              title: AppLocalizations.of(context).homeLoadFailed,
              onRetry: () => _runSearch(1),
            )
          : _results.isEmpty
          ? _buildNoResults(provider)
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    AppLocalizations.of(context).searchResultsFound(_total),
                    style: TextStyle(color: Colors.grey[600], fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return GridView.builder(
                        controller: _scroll,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        clipBehavior: Clip.none,
                        gridDelegate: ProductCardMetrics.delegate(
                          width: constraints.maxWidth - 24,
                        ),
                        itemCount: _results.length + (_loadingMore ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index >= _results.length) {
                            return const Center(
                              child: SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            );
                          }
                          if (index >= _results.length - 2) {
                            WidgetsBinding.instance.addPostFrameCallback(
                              (_) => _loadMore(),
                            );
                          }
                          final product = _results[index];
                          return GestureDetector(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    ProductDetailScreen(productId: product.id),
                              ),
                            ),
                            child: ProductCard(product: product),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  /// The resting state of search: cream header, product rails and the
  /// floating cart pill. Tapping search or the mic swaps in the text field.
  Widget _buildBrowse(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Column(
          children: [
            _buildBrowseHeader(),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: SearchBrowseRails(bottomPadding: 96 + bottomInset),
                  ),
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: bottomInset + 10,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Expanded(child: ViewCartPill()),
                        const SizedBox(width: 10),
                        VoiceSearchButton(onTap: _openVoiceSheet),
                      ],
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

  Widget _buildBrowseHeader() {
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_creamTop, _creamBottom],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
      ),
      padding: EdgeInsets.fromLTRB(
        14,
        MediaQuery.paddingOf(context).top + 8,
        14,
        16,
      ),
      child: Row(
        children: [
          _roundHeaderButton(
            icon: Iconsax.arrow_left_copy,
            label: 'Back',
            onTap: () => Navigator.maybePop(context),
          ),
          Expanded(
            child: Center(
              child: Text(
                l10n.voiceShoppingList,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: AppConstants.textPrimaryColor,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ),
          _roundHeaderButton(
            icon: Iconsax.search_normal_1_copy,
            label: 'Search',
            onTap: _enterField,
          ),
        ],
      ),
    );
  }

  Widget _roundHeaderButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      label: label,
      child: Pressable(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: _hairLine),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x101C2532),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Icon(icon, size: 20, color: AppConstants.textPrimaryColor),
          ),
        ),
      ),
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
              style: TextStyle(fontSize: 16, color: Colors.grey[500]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (_history.isNotEmpty) ...[
              const SizedBox(height: 24),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.searchRecent,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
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
                        style: const TextStyle(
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
                      onPressed: () => _setQuery(term),
                    ),
                ],
              ),
            ],
            if (suggestions.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(
                l10n.searchTrySearching,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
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
              style: TextStyle(fontSize: 16, color: Colors.grey[600]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            Text(
              l10n.searchNoResultsBody,
              style: TextStyle(fontSize: 13, color: Colors.grey[500]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (nearest.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                l10n.searchDidYouMean,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: Colors.grey[600]),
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
