// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for seller dashboard screen.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../services/supabase_service.dart';
import '../../utils/constants.dart';
import '../../utils/format.dart';
import '../../utils/safe_state.dart';
import '../../utils/tokens.dart';
import '../../widgets/app_network_image.dart';
import '../../widgets/notification_bell.dart';
import '../../widgets/pressable.dart';
import '../../widgets/role_bottom_nav.dart';
import '../../widgets/role_common.dart';
import 'add_product_screen.dart';
import 'seller_more_screen.dart';
import 'seller_orders_screen.dart';
import 'seller_product_detail_screen.dart';
import 'seller_products_screen.dart';
import 'store_profile_screen.dart';

class SellerDashboardScreen extends StatefulWidget {
  const SellerDashboardScreen({super.key});

  @override
  State<SellerDashboardScreen> createState() => _SellerDashboardScreenState();
}

class _SellerDashboardScreenState extends State<SellerDashboardScreen> {
  static const _activeStatuses = {
    'pending',
    'confirmed',
    'preparing',
    'ready_for_pickup',
    'out_for_delivery',
  };

  bool _isLoading = true;
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _orders = [];
  double? _avgRating;
  int _ratingCount = 0;
  double _netEarnings = 0;
  String? _storeId;
  String? _storeName;
  bool? _storeOpen;
  bool? _storeApproved;
  int _orderCount = 0;
  bool _loadFailed = false;

  int _chartDays = 7;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final userId = context.read<AuthProvider>().userId;
    safeSetState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    try {
      final products = await SupabaseService.client
          .from('products')
          .select(
            'id, name, price, stock, is_active, image_url, image_urls, categories(name)',
          )
          .eq('seller_id', userId)
          .order('created_at', ascending: false);
      final orders = await SupabaseService.client
          .from('orders')
          .select('id, status, total_amount, created_at, seller_payout')
          .eq('seller_id', userId)
          .order('created_at', ascending: false)
          .limit(1000);
      final store = await SupabaseService.client
          .from('stores')
          .select('id, name, is_open, is_approved')
          .eq('owner_id', userId)
          .maybeSingle();

      final productIds = products
          .map((p) => p['id'] as String)
          .toList(growable: false);
      List<Map<String, dynamic>> reviews = [];
      if (productIds.isNotEmpty) {
        reviews = List<Map<String, dynamic>>.from(
          await SupabaseService.client
              .from('reviews')
              .select('rating')
              .inFilter('product_id', productIds),
        );
      }

      safeSetState(() {
        _products = List<Map<String, dynamic>>.from(products);
        _orders = List<Map<String, dynamic>>.from(orders);
        _storeId = store?['id'] as String?;
        _storeName = store?['name'] as String?;
        _storeOpen = store?['is_open'] as bool?;
        _storeApproved = store?['is_approved'] as bool?;
        _orderCount = _orders.length;
        _ratingCount = reviews.length;
        _avgRating = reviews.isEmpty
            ? null
            : reviews.fold<num>(0, (sum, r) => sum + (r['rating'] as num)) /
                  reviews.length;
        _netEarnings = _orders
            .where((o) => o['status'] == 'delivered')
            .fold<double>(
              0,
              (sum, o) => sum + ((o['seller_payout'] as num?)?.toDouble() ?? 0),
            );
      });
    } catch (_) {
      safeSetState(() => _loadFailed = true);
    }
    safeSetState(() => _isLoading = false);
  }

  int _stockOf(Map<String, dynamic> p) => (p['stock'] as num?)?.toInt() ?? 0;

  int get _soldOutCount => _products.where((p) => _stockOf(p) <= 0).length;

  int get _lowStockCount => _products.where((p) {
    final stock = _stockOf(p);
    return stock > 0 && stock <= 5;
  }).length;

  int _countStatus(bool Function(String status) test) =>
      _orders.where((o) => test(o['status'] as String? ?? '')).length;

  int get _activeCount =>
      _orders.where((o) => _activeStatuses.contains(o['status'])).length;

  int get _deliveredCount => _countStatus((s) => s == 'delivered');

  int get _cancelledCount => _countStatus((s) => s == 'cancelled');

  static double _sum(List<Map<String, dynamic>> orders, String key) => orders
      .fold<double>(0, (sum, o) => sum + ((o[key] as num?)?.toDouble() ?? 0));

  static bool _isToday(Map<String, dynamic> o) {
    final at = DateTime.tryParse(o['created_at'] as String? ?? '');
    return at != null && DateUtils.isSameDay(at.toLocal(), DateTime.now());
  }

  List<Map<String, dynamic>> get _todayOrders =>
      _orders.where(_isToday).toList(growable: false);

  double get _todaySales => _sum(
    _todayOrders
        .where((o) => o['status'] != 'cancelled')
        .toList(growable: false),
    'total_amount',
  );

  double get _todayEarnings => _sum(
    _todayOrders
        .where((o) => o['status'] == 'delivered')
        .toList(growable: false),
    'seller_payout',
  );

  double get _totalSales => _sum(
    _orders.where((o) => o['status'] != 'cancelled').toList(growable: false),
    'total_amount',
  );

  List<(DateTime, double)> get _salesEntries {
    final out = <(DateTime, double)>[];
    for (final o in _orders) {
      if (o['status'] == 'cancelled') continue;
      final at = DateTime.tryParse(o['created_at'] as String? ?? '');
      if (at == null) continue;
      out.add((at.toLocal(), (o['total_amount'] as num?)?.toDouble() ?? 0));
    }
    return out;
  }

  List<(String, int)> get _categoryCounts {
    final counts = <String, int>{};
    for (final p in _products) {
      final name =
          ((p['categories'] as Map?)?['name'] as String?)?.trim() ?? '';
      final key = name.isEmpty ? '—' : name;
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final list = [for (final e in counts.entries) (e.key, e.value)]
      ..sort((a, b) => b.$2.compareTo(a.$2));
    return list;
  }

  static String _statusLabel(String status) => status
      .split('_')
      .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
      .join(' ');

  static Color _statusColor(String status) {
    switch (status) {
      case 'delivered':
        return AppConstants.successColor;
      case 'cancelled':
        return AppConstants.dangerColor;
      case 'out_for_delivery':
      case 'ready_for_pickup':
        return AppConstants.primaryColor;
      default:
        return const Color(0xFFB66A12);
    }
  }

  Future<void> _toggleStore(bool open) async {
    final id = _storeId;
    if (id == null) {
      _openStoreProfile();
      return;
    }
    final l10n = AppLocalizations.of(context);
    final previous = _storeOpen;
    safeSetState(() => _storeOpen = open);
    try {
      await SupabaseService.client
          .from('stores')
          .update({'is_open': open})
          .eq('id', id);
    } catch (_) {
      safeSetState(() => _storeOpen = previous);
      if (mounted) roleSay(context, l10n.sellerDashStoreToggleFailed);
    }
  }

  Future<void> _addProduct() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const AddProductScreen()),
    );
    if (saved == true) _load();
  }

  void _goToTab(int index) {
    if (index == 0) return;
    Widget screen;
    switch (index) {
      case 1:
        screen = const SellerProductsScreen();
        break;
      case 2:
        screen = const SellerOrdersScreen();
        break;
      default:
        screen = const SellerMoreScreen();
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    ).then((_) => _load());
  }

  void _openStoreProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StoreProfileScreen()),
    ).then((_) => _load());
  }

  void _openProductDetail(Map<String, dynamic> product) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SellerProductDetailScreen(product: product),
      ),
    ).then((_) => _load());
  }

  Widget _header(AppLocalizations l10n, AuthProvider auth) {
    final name = auth.userName.trim();
    final first = name.isEmpty ? '' : name.split(' ').first;
    final url = auth.avatarUrl;
    final storeName = _storeName?.trim();
    final subtitle = (storeName != null && storeName.isNotEmpty)
        ? storeName
        : auth.email.trim();
    return Container(
      color: Colors.white,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 14),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: AppConstants.primaryColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: url != null && url.isNotEmpty
                    ? AppNetworkImage(url, fit: BoxFit.cover)
                    : Center(
                        child: Text(
                          first.isEmpty ? '?' : first[0].toUpperCase(),
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                            color: AppConstants.primaryColor,
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      label: l10n.sellerDashTitle,
                      child: Text(
                        l10n.sellerDashHi(first),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppConstants.textSecondaryColor,
                        ),
                      ),
                  ],
                ),
              ),
              const NotificationBell(),
              const SizedBox(width: 4),
              _StorePill(
                open: _storeId == null ? null : (_storeOpen ?? false),
                openLabel: l10n.sellerDashOpenPill,
                closedLabel: l10n.sellerDashClosedPill,
                setUpLabel: l10n.sellerDashSetUpPill,
                onChanged: _toggleStore,
                onSetUp: _openStoreProfile,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String text, {Widget? trailing}) => Padding(
    padding: const EdgeInsets.only(
      top: AppSpacing.xl,
      bottom: AppSpacing.sectionGap,
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
        ),
        if (trailing != null) trailing,
      ],
    ),
  );

  Widget _viewAll(AppLocalizations l10n, VoidCallback onTap) => Pressable(
    child: TextButton(
      onPressed: onTap,
      child: Text(
        l10n.sellerDashViewAll,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );

  Widget _buildProductsPreview(AppLocalizations l10n) {
    if (_products.isEmpty) {
      return RoleEmpty(
        icon: Iconsax.shopping_bag_copy,
        title: l10n.sellerDashNoProducts,
        message: l10n.sellerDashNoProductsBody,
      );
    }
    return SizedBox(
      height: 130,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _products.length.clamp(0, 8),
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final p = _products[index];
          final imageUrl = p['image_url'] as String?;
          return GestureDetector(
            onTap: () => _openProductDetail(p),
            child: Container(
              width: 100,
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: AppRadius.card,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: SizedBox(
                      width: 84,
                      height: 64,
                      child: (imageUrl == null || imageUrl.isEmpty)
                          ? Container(
                              color: AppConstants.accentColor.withValues(alpha: 0.3),
                            )
                          : ColoredBox(
                              color: Colors.white,
                              child: AppNetworkImage(
                                imageUrl,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => Container(
                                  color: AppConstants.accentColor.withValues(
                                    alpha: 0.3,
                                  ),
                                ),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    p['name'] as String? ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    formatRupees((p['price'] as num?) ?? 0),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppConstants.primaryColor,
                      fontWeight: FontWeight.w600,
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

  Widget _buildRecentOrders(AppLocalizations l10n) {
    if (_orders.isEmpty) {
      return RoleEmptyNote(
        icon: Iconsax.receipt_copy,
        message: l10n.sellerDashNoOrdersBody,
      );
    }
    return Column(
      children: _orders.take(5).map((o) {
        final status = o['status'] as String? ?? '';
        final id = o['id'] as String? ?? '';
        final shortId = id.length > 8 ? id.substring(0, 8) : id;
        return Pressable(
          child: GestureDetector(
            onTap: () => _goToTab(2),
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: AppRadius.card,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.sellerDashOrderNumber(shortId),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _statusLabel(status),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _statusColor(status),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatRupees((o['total_amount'] as num?) ?? 0),
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = context.watch<AuthProvider>();
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final date = '${two(now.day)}-${two(now.month)}-${now.year}';
    final hasStore = _storeId != null;
    final needsSetup = !hasStore || _storeApproved != true;
    final ratingValue = _avgRating == null
        ? '—'
        : '★ ${_avgRating!.toStringAsFixed(1)}';
    final ratingLabel = _avgRating == null
        ? l10n.sellerDashNoReviews
        : l10n.sellerDashReviewCount(_ratingCount);

    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      extendBody: true,
      bottomNavigationBar: RoleBottomNav(
        currentIndex: 0,
        onTap: _goToTab,
        items: [
          (
            outline: Iconsax.home_copy,
            filled: Iconsax.home_copy,
            label: l10n.sellerDashNavHome,
          ),
          (
            outline: Iconsax.shopping_bag_copy,
            filled: Iconsax.shopping_bag_copy,
            label: l10n.sellerDashNavProducts,
          ),
          (
            outline: Iconsax.box_tick_copy,
            filled: Iconsax.box_tick_copy,
            label: l10n.sellerDashNavOrders,
          ),
          (
            outline: Iconsax.profile_circle_copy,
            filled: Iconsax.profile_circle_copy,
            label: l10n.sellerDashNavMore,
          ),
        ],
      ),
      body: Column(
        children: [
          _header(l10n, auth),
          Expanded(
            child: RoleBody(
              loading: _isLoading,
              loadingMessage: l10n.sellerDashLoading,
              failed: _loadFailed,
              errorTitle: l10n.sellerDashLoadFailed,
              onRetry: _load,
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
                  children: [
                    if (needsSetup)
                      _StoreSetupCard(
                        title:
                            (hasStore &&
                                (_storeName?.trim().isNotEmpty ?? false))
                            ? _storeName!.trim()
                            : l10n.sellerDashSetupTitle,
                        body: l10n.sellerDashSetupBody,
                        badges: [
                          if (hasStore)
                            (
                              (_storeOpen ?? false)
                                  ? Iconsax.shop_copy
                                  : Iconsax.shop_remove_copy,
                              (_storeOpen ?? false)
                                  ? l10n.sellerDashOpenForOrders
                                  : l10n.sellerDashCurrentlyClosed,
                              (_storeOpen ?? false)
                                  ? const Color(0xFF1E9E6A)
                                  : const Color(0xFFB66A12),
                            )
                          else
                            (
                              Iconsax.shop_remove_copy,
                              l10n.sellerDashSetupNeeded,
                              const Color(0xFFB66A12),
                            ),
                          if (_storeApproved == true)
                            (
                              Iconsax.verify_copy,
                              l10n.sellerDashApproved,
                              const Color(0xFF1E9E6A),
                            )
                          else
                            (
                              Iconsax.clock_copy,
                              l10n.sellerDashApprovalPending,
                              const Color(0xFFB66A12),
                            ),
                        ],
                        actionLabel: hasStore
                            ? l10n.sellerDashManageStore
                            : l10n.sellerDashCompleteStore,
                        onAction: _openStoreProfile,
                      ),
                    _sectionTitle(
                      l10n.sellerDashTodayPerformance,
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppConstants.primaryColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          date,
                          maxLines: 1,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppConstants.primaryColor,
                          ),
                        ),
                      ),
                    ),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.55,
                      children: [
                        _TodayTile(
                          icon: Iconsax.box_copy,
                          value: '${_todayOrders.length}',
                          label: l10n.sellerDashTodayOrders,
                          onTap: () => _goToTab(2),
                        ),
                        _TodayTile(
                          icon: Iconsax.money_recive_copy,
                          value: formatRupees(_todaySales),
                          label: l10n.sellerDashTodaySales,
                        ),
                        _TodayTile(
                          icon: Iconsax.wallet_3_copy,
                          value: formatRupees(_todayEarnings),
                          label: l10n.sellerDashTodayEarnings,
                          onTap: () => _goToTab(3),
                        ),
                        _TodayTile(
                          icon: Iconsax.clock_copy,
                          value: '$_activeCount',
                          label: l10n.sellerDashPendingOrders,
                          onTap: () => _goToTab(2),
                        ),
                      ],
                    ),
                    _sectionTitle(l10n.sellerDashStoreOverview),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 2.3,
                      children: [
                        _OverviewTile(
                          icon: Iconsax.shopping_bag_copy,
                          title: l10n.sellerDashStatProducts,
                          value: '${_products.length}',
                          onTap: () => _goToTab(1),
                        ),
                        _OverviewTile(
                          icon: Iconsax.box_copy,
                          title: l10n.sellerDashTotalOrders,
                          value: '$_orderCount',
                          onTap: () => _goToTab(2),
                        ),
                        _OverviewTile(
                          icon: Iconsax.wallet_3_copy,
                          title: l10n.sellerDashBalance,
                          value: formatRupees(_netEarnings),
                          onTap: () => _goToTab(3),
                        ),
                        _OverviewTile(
                          icon: Iconsax.star_1_copy,
                          title: l10n.sellerDashRating,
                          value: ratingValue,
                          onTap: () => _goToTab(3),
                        ),
                      ],
                    ),
                    _sectionTitle(l10n.sellerDashOrdersStatus),
                    _StatusChart(
                      parts: [
                        (l10n.sellerDashPerfActive, _activeCount),
                        (l10n.sellerDashPerfDelivered, _deliveredCount),
                        (l10n.sellerDashPerfCancelled, _cancelledCount),
                      ],
                      leftLabel: l10n.sellerDashTotalSales,
                      leftValue: formatRupees(_totalSales),
                      rightLabel: ratingLabel,
                      rightValue: ratingValue,
                    ),
                    _sectionTitle(l10n.sellerDashSalesChart),
                    _SalesChart(
                      entries: _salesEntries,
                      days: _chartDays,
                      label7: l10n.sellerDashLast7,
                      label30: l10n.sellerDashLast30,
                      onDays: (d) => safeSetState(() => _chartDays = d),
                    ),
                    _sectionTitle(l10n.sellerDashPerformance),
                    _PerformanceCard(
                      total: _orderCount,
                      active: _activeCount,
                      delivered: _deliveredCount,
                      cancelled: _cancelledCount,
                      labels: (
                        total: l10n.sellerDashPerfTotal,
                        active: l10n.sellerDashPerfActive,
                        delivered: l10n.sellerDashPerfDelivered,
                        cancelled: l10n.sellerDashPerfCancelled,
                        success: l10n.sellerDashSuccessRate,
                        cancelRate: l10n.sellerDashCancelRate,
                        progress: l10n.sellerDashInProgress,
                      ),
                    ),
                    if (_products.isNotEmpty) ...[
                      _sectionTitle(l10n.sellerDashInventory),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 1.55,
                        children: [
                          _TodayTile(
                            icon: Iconsax.warning_2_copy,
                            value: '$_lowStockCount',
                            label: l10n.sellerDashLowStockTile,
                            onTap: () => _goToTab(1),
                          ),
                          _TodayTile(
                            icon: Iconsax.box_remove_copy,
                            value: '$_soldOutCount',
                            label: l10n.sellerDashSoldOut,
                            onTap: () => _goToTab(1),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _CategoryCountCard(counts: _categoryCounts),
                    ],
                    _sectionTitle(l10n.sellerDashQuickActions),
                    Row(
                      children: [
                        Expanded(
                          child: _QuickAction(
                            icon: Iconsax.add_square_copy,
                            label: l10n.sellerDashAddProduct,
                            onTap: _addProduct,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _QuickAction(
                            icon: Iconsax.box_tick_copy,
                            label: l10n.sellerDashStatOrders,
                            onTap: () => _goToTab(2),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _QuickAction(
                            icon: Iconsax.shop_copy,
                            label: l10n.sellerDashStore,
                            onTap: _openStoreProfile,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _SellerCopilotCard(
                      lowStock: _lowStockCount,
                      soldOut: _soldOutCount,
                      productCount: _products.length,
                      rating: _avgRating,
                      onTap: () => _goToTab(1),
                    ),
                    _sectionTitle(
                      l10n.sellerDashMyProducts,
                      trailing: _viewAll(l10n, () => _goToTab(1)),
                    ),
                    _buildProductsPreview(l10n),
                    _sectionTitle(
                      l10n.sellerDashRecentOrders,
                      trailing: _viewAll(l10n, () => _goToTab(2)),
                    ),
                    _buildRecentOrders(l10n),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StorePill extends StatelessWidget {
  final bool? open;
  final String openLabel;
  final String closedLabel;
  final String setUpLabel;
  final ValueChanged<bool> onChanged;
  final VoidCallback onSetUp;

  const _StorePill({
    required this.open,
    required this.openLabel,
    required this.closedLabel,
    required this.setUpLabel,
    required this.onChanged,
    required this.onSetUp,
  });

  @override
  Widget build(BuildContext context) {
    const knob = 26.0;
    final isOpen = open == true;
    return Pressable(
      child: GestureDetector(
        onTap: open == null ? onSetUp : () => onChanged(!isOpen),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: 38,
          padding: open == null
              ? const EdgeInsets.symmetric(horizontal: 14)
              : const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: isOpen ? AppConstants.primaryColor : const Color(0xFFD9D9D9),
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: open == null
              ? Center(
                  widthFactor: 1,
                  child: Text(
                    setUpLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppConstants.textPrimaryColor,
                    ),
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!isOpen) ...[
                      Container(
                        width: knob,
                        height: knob,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ] else
                      const SizedBox(width: 6),
                    Text(
                      isOpen ? openLabel : closedLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: isOpen
                            ? Colors.white
                            : AppConstants.textPrimaryColor,
                      ),
                    ),
                    if (isOpen) ...[
                      const SizedBox(width: 8),
                      Container(
                        width: knob,
                        height: knob,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ] else
                      const SizedBox(width: 6),
                  ],
                ),
        ),
      ),
    );
  }
}

class _StoreSetupCard extends StatelessWidget {
  final String title;
  final String body;
  final List<(IconData, String, Color)> badges;
  final String actionLabel;
  final VoidCallback onAction;

  const _StoreSetupCard({
    required this.title,
    required this.body,
    required this.badges,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: AppSpacing.lg),
      padding: const EdgeInsets.all(18),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: AppConstants.primaryColor,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: const Icon(Iconsax.shop_copy, color: Colors.white, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: AppConstants.textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (icon, label, color) in badges)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 14, color: color),
                      const SizedBox(width: 5),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onAction,
              icon: const Icon(Iconsax.edit_2_copy, size: 18),
              label: Text(
                actionLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppConstants.primaryColor,
                side: const BorderSide(color: AppConstants.primaryColor),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.button),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final VoidCallback? onTap;

  const _TodayTile({
    required this.icon,
    required this.value,
    required this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: AppRadius.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: AppConstants.primaryColor, size: 26),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppConstants.textSecondaryColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OverviewTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final VoidCallback? onTap;

  const _OverviewTile({
    required this.icon,
    required this.title,
    required this.value,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: AppRadius.card,
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                  color: Color(0xFFEFEFEF),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        value,
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppConstants.textSecondaryColor,
                        ),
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
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: AppRadius.card,
          ),
          child: Column(
            children: [
              Icon(icon, color: AppConstants.primaryColor, size: 26),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusChart extends StatelessWidget {
  final List<(String, int)> parts;
  final String leftLabel;
  final String leftValue;
  final String rightLabel;
  final String rightValue;

  const _StatusChart({
    required this.parts,
    required this.leftLabel,
    required this.leftValue,
    required this.rightLabel,
    required this.rightValue,
  });

  static const _shades = [
    AppConstants.primaryColor,
    Color(0xFFFF9D52),
    Color(0xFFFFCFA6),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.card,
      ),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 130,
                height: 70,
                child: CustomPaint(
                  painter: _HalfRingPainter(
                    values: [for (final p in parts) p.$2],
                    colors: _shades,
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  children: [
                    for (var i = 0; i < parts.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: _shades[i % _shades.length],
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                parts[i].$1,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: AppConstants.textSecondaryColor,
                                ),
                              ),
                            ),
                            Text(
                              '${parts[i].$2}',
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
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
          const Divider(height: 28, color: Color(0xFFEBEBEB)),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      leftLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppConstants.textSecondaryColor,
                      ),
                    ),
                    Text(
                      leftValue,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      rightLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppConstants.textSecondaryColor,
                      ),
                    ),
                    Text(
                      rightValue,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HalfRingPainter extends CustomPainter {
  final List<int> values;
  final List<Color> colors;

  const _HalfRingPainter({required this.values, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 26.0;
    final radius = math.min(size.width / 2, size.height) - stroke / 2;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height),
      radius: radius,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final total = values.fold<int>(0, (a, b) => a + b);
    if (total == 0) {
      paint.color = const Color(0xFFEFEFEF);
      canvas.drawArc(rect, math.pi, math.pi, false, paint);
      return;
    }
    var start = math.pi;
    for (var i = 0; i < values.length; i++) {
      if (values[i] == 0) continue;
      final sweep = math.pi * values[i] / total;
      paint.color = colors[i % colors.length];
      canvas.drawArc(rect, start, sweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_HalfRingPainter old) =>
      old.values.join(',') != values.join(',');
}

class _SalesChart extends StatelessWidget {
  final List<(DateTime, double)> entries;
  final int days;
  final String label7;
  final String label30;
  final ValueChanged<int> onDays;

  const _SalesChart({
    required this.entries,
    required this.days,
    required this.label7,
    required this.label30,
    required this.onDays,
  });

  List<double> _series(int n, {int offset = 0}) {
    final today = DateUtils.dateOnly(DateTime.now());
    final out = List<double>.filled(n, 0);
    for (final (at, amount) in entries) {
      final ago = today.difference(DateUtils.dateOnly(at)).inDays - offset;
      if (ago >= 0 && ago < n) out[n - 1 - ago] += amount;
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final series = _series(days);
    final total = series.fold<double>(0, (a, b) => a + b);
    final before = _series(days, offset: days).fold<double>(0, (a, b) => a + b);
    final up = total >= before;
    final today = DateUtils.dateOnly(DateTime.now());
    final first = today.subtract(Duration(days: days - 1));
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    String day(DateTime d) => '${d.day} ${months[d.month - 1]}';
    const axis = TextStyle(
      fontSize: 12.5,
      color: AppConstants.textSecondaryColor,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    formatRupees(total),
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                up ? Iconsax.trend_up_copy : Iconsax.trend_down_copy,
                color: up
                    ? AppConstants.successColor
                    : AppConstants.dangerColor,
                size: 22,
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(
                    color: AppConstants.primaryColor.withValues(alpha: 0.5),
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: days,
                    isDense: true,
                    icon: const Icon(
                      Iconsax.arrow_down_1_copy,
                      size: 16,
                      color: AppConstants.primaryColor,
                    ),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppConstants.primaryColor,
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 7,
                        child: Text(
                          label7,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      DropdownMenuItem(
                        value: 30,
                        child: Text(
                          label30,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) onDays(v);
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 170,
            width: double.infinity,
            child: CustomPaint(painter: _LinePainter(values: series)),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 34),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(day(first), maxLines: 1, style: axis),
                Text(day(today), maxLines: 1, style: axis),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  final List<double> values;

  const _LinePainter({required this.values});

  @override
  void paint(Canvas canvas, Size size) {
    const left = 34.0;
    const color = AppConstants.primaryColor;
    final top = values.fold<double>(0, math.max);

    final step = top <= 0 ? 30.0 : ((top / 4) / 10).ceil() * 10.0;
    final scale = step * 4;
    final width = size.width - left;
    final grid = Paint()
      ..color = const Color(0xFFEFEFEF)
      ..strokeWidth = 1;
    final text = TextPainter(textDirection: TextDirection.ltr);
    for (var i = 0; i <= 4; i++) {
      final y = size.height - size.height * i / 4;
      if (i > 0) canvas.drawLine(Offset(left, y), Offset(size.width, y), grid);
      text.text = TextSpan(
        text: (step * i).round().toString(),
        style: const TextStyle(
          fontSize: 11,
          color: AppConstants.textSecondaryColor,
        ),
      );
      text.layout();
      text.paint(canvas, Offset(0, y - text.height / 2));
    }
    if (values.isEmpty) return;
    Offset point(int i) {
      final x = values.length == 1
          ? left + width
          : left + width * i / (values.length - 1);
      return Offset(x, size.height - size.height * values[i] / scale);
    }

    final line = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i < values.length; i++) {
      line.lineTo(point(i).dx, point(i).dy);
    }
    final fill = Path.from(line)
      ..lineTo(point(values.length - 1).dx, size.height)
      ..lineTo(point(0).dx, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.28), color.withValues(alpha: 0.02)],
        ).createShader(Rect.fromLTWH(left, 0, width, size.height)),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(point(values.length - 1), 5.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.values.join(',') != values.join(',');
}

class _PerformanceCard extends StatelessWidget {
  final int total;
  final int active;
  final int delivered;
  final int cancelled;
  final ({
    String total,
    String active,
    String delivered,
    String cancelled,
    String success,
    String cancelRate,
    String progress,
  })
  labels;

  const _PerformanceCard({
    required this.total,
    required this.active,
    required this.delivered,
    required this.cancelled,
    required this.labels,
  });

  @override
  Widget build(BuildContext context) {
    double share(int n) => total == 0 ? 0 : n / total;
    Widget figure(String label, int value, CrossAxisAlignment align) =>
        Expanded(
          child: Column(
            crossAxisAlignment: align,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppConstants.textSecondaryColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$value',
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        );
    Widget rate(String label, double value) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    color: AppConstants.textSecondaryColor,
                  ),
                ),
              ),
              Text(
                '${(value * 100).round()}%',
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 9,
              backgroundColor: AppConstants.primaryColor.withValues(alpha: 0.12),
              color: AppConstants.primaryColor,
            ),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.card,
      ),
      child: Column(
        children: [
          Row(
            children: [
              figure(labels.total, total, CrossAxisAlignment.start),
              figure(labels.active, active, CrossAxisAlignment.center),
              figure(labels.delivered, delivered, CrossAxisAlignment.center),
              figure(labels.cancelled, cancelled, CrossAxisAlignment.end),
            ],
          ),
          const Divider(height: 28, color: Color(0xFFEBEBEB)),
          rate(labels.success, share(delivered)),
          rate(labels.cancelRate, share(cancelled)),
          rate(labels.progress, share(active)),
        ],
      ),
    );
  }
}

class _CategoryCountCard extends StatelessWidget {
  final List<(String, int)> counts;

  const _CategoryCountCard({required this.counts});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final top = counts.isEmpty ? 1 : counts.first.$2;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.sellerDashCategoryCount,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 14),
          for (final (name, count) in counts.take(6))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5),
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: count / top,
                        minHeight: 9,
                        backgroundColor: AppConstants.primaryColor.withValues(
                          alpha: 0.12,
                        ),
                        color: AppConstants.primaryColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 26,
                    child: Text(
                      '$count',
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SellerCopilotCard extends StatelessWidget {
  final int lowStock;
  final int soldOut;
  final int productCount;
  final double? rating;
  final VoidCallback onTap;

  const _SellerCopilotCard({
    required this.lowStock,
    required this.soldOut,
    required this.productCount,
    required this.rating,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final currentRating = rating;
    final (String headline, String detail) = soldOut > 0
        ? (
            l10n.sellerDashCopilotSoldOut(soldOut),
            l10n.sellerDashCopilotSoldOutBody,
          )
        : lowStock > 0
        ? (
            l10n.sellerDashCopilotLowStock(lowStock),
            l10n.sellerDashCopilotLowStockBody,
          )
        : currentRating != null && currentRating < 4.0
        ? (l10n.sellerDashCopilotReview, l10n.sellerDashCopilotReviewBody)
        : productCount == 0
        ? (l10n.sellerDashCopilotGood, l10n.sellerDashCopilotFirstProduct)
        : (l10n.sellerDashCopilotGood, l10n.sellerDashCopilotGoodBody);
    return Pressable(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: AppRadius.card,
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppConstants.primaryColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: const Icon(
                  Iconsax.magic_star_copy,
                  color: AppConstants.primaryColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.sellerDashCopilotTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppConstants.textSecondaryColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      headline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppConstants.textSecondaryColor,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Iconsax.arrow_right_3_copy, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
