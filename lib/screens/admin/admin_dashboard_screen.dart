// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for admin dashboard screen.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/edit_mode_provider.dart';
import '../../services/firebase_service.dart';
import '../../utils/format.dart';
import '../../utils/safe_state.dart';
import '../../utils/tokens.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/notification_bell.dart';
import '../../widgets/pressable.dart';
import '../../widgets/role_bottom_nav.dart';
import '../../widgets/role_common.dart';
import '../auth/login_screen.dart';
import '../main_shell.dart';
import 'admin_approvals_screen.dart';
import 'admin_banners_screen.dart';
import 'admin_bg_removal_screen.dart';
import 'admin_categories_screen.dart';
import 'admin_moderation_screen.dart';
import 'admin_modules_hub_screen.dart';
import 'admin_order_issues_screen.dart';
import 'admin_orders_screen.dart';
import 'admin_payouts_screen.dart';
import 'admin_reliability_screen.dart';
import 'admin_return_requests_screen.dart';
import 'admin_risk_alerts_screen.dart';
import 'admin_sponsored_slots_screen.dart';
import 'admin_support_screen.dart';
import 'admin_users_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _Snapshot {
  int todayOrders = 0;
  int yesterdayOrders = 0;
  double todayGmv = 0;
  double yesterdayGmv = 0;
  int todayCancelled = 0;
  int yesterdayCancelled = 0;
  int todayDelivered = 0;

  int pending = 0;
  int confirmed = 0;
  int preparing = 0;
  int ready = 0;
  int outForDelivery = 0;
  int ridersOnline = 0;

  int sellerApplications = 0;
  int riderApplications = 0;
  int pendingPayouts = 0;
  int pendingReturns = 0;
  int openIssues = 0;
  int unreadChats = 0;
  int pendingBoosts = 0;
  int stuckOrders = 0;
  int outOfStock = 0;

  List<double> weekRevenue = List<double>.filled(7, 0);
  List<int> weekOrders = List<int>.filled(7, 0);
  double previousWeekRevenue = 0;

  int customers = 0;
  int sellers = 0;
  int sellersApproved = 0;
  int riders = 0;
  int products = 0;
  int productsActive = 0;

  List<_TopSeller> topSellers = const [];
  List<Map<String, dynamic>> recentOrders = const [];

  int get actionItems =>
      sellerApplications +
      riderApplications +
      pendingPayouts +
      pendingReturns +
      openIssues +
      unreadChats +
      pendingBoosts +
      stuckOrders +
      outOfStock;

  double get weekRevenueTotal => weekRevenue.fold(0, (a, b) => a + b);
  int get weekOrdersTotal => weekOrders.fold(0, (a, b) => a + b);
  int get liveOrders =>
      pending + confirmed + preparing + ready + outForDelivery;
}

class _TopSeller {
  final String id;

  final String name;
  final double revenue;
  final int orders;
  const _TopSeller({
    required this.id,
    required this.name,
    required this.revenue,
    required this.orders,
  });
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  bool _isLoading = true;
  bool _loadFailed = false;
  _Snapshot _data = _Snapshot();

  static const _activeStatuses = [
    'pending',
    'confirmed',
    'preparing',
    'ready_for_pickup',
    'out_for_delivery',
  ];
  static const _applicationStatuses = ['PENDING_VERIFICATION', 'UNDER_REVIEW'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    safeSetState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    try {
      final client = FirebaseService.client;
      final s = _Snapshot();
      final now = DateTime.now();
      final today = DateUtils.dateOnly(now);
      final twoWeeksAgo = today.subtract(const Duration(days: 13));

      final fortnight = await client
          .from('orders')
          .select('total_amount, created_at, status, seller_id')
          .gte('created_at', twoWeeksAgo.toUtc().toIso8601String());
      final bySeller = <String, _TopSeller>{};
      for (final row in fortnight) {
        final at = DateTime.tryParse(row['created_at'] as String? ?? '')
            ?.toLocal();
        if (at == null) continue;
        final day = DateUtils.dateOnly(at);
        final status = row['status'] as String? ?? '';
        final cancelled = status == 'cancelled';
        final amount = (row['total_amount'] as num?)?.toDouble() ?? 0;
        final ago = today.difference(day).inDays;

        if (ago == 0) {
          s.todayOrders++;
          if (cancelled) {
            s.todayCancelled++;
          } else {
            s.todayGmv += amount;
          }
          if (status == 'delivered') s.todayDelivered++;
        } else if (ago == 1) {
          s.yesterdayOrders++;
          if (cancelled) {
            s.yesterdayCancelled++;
          } else {
            s.yesterdayGmv += amount;
          }
        }
        if (cancelled) continue;
        if (ago >= 0 && ago < 7) {
          s.weekRevenue[6 - ago] += amount;
          s.weekOrders[6 - ago]++;
          final sellerId = row['seller_id'] as String?;
          if (sellerId != null) {
            final prev = bySeller[sellerId];
            bySeller[sellerId] = _TopSeller(
              id: sellerId,
              name: '',
              revenue: (prev?.revenue ?? 0) + amount,
              orders: (prev?.orders ?? 0) + 1,
            );
          }
        } else if (ago >= 7 && ago < 14) {
          s.previousWeekRevenue += amount;
        }
      }

      final ranked = bySeller.values.toList()
        ..sort((a, b) => b.revenue.compareTo(a.revenue));
      final top = ranked.take(3).toList();
      if (top.isNotEmpty) {
        final names = <String, String>{};
        final sellerRows = await client
            .from('sellers')
            .select('id, business_name')
            .inFilter('id', top.map((t) => t.id).toList());
        for (final row in sellerRows) {
          names[row['id'] as String] = (row['business_name'] as String?) ?? '';
        }
        s.topSellers = [
          for (final t in top)
            _TopSeller(
              id: t.id,
              name: (names[t.id] ?? '').trim(),
              revenue: t.revenue,
              orders: t.orders,
            ),
        ];
      }

      final live = await client
          .from('orders')
          .select('status, created_at')
          .inFilter('status', _activeStatuses);
      final stuckBefore = now.subtract(const Duration(hours: 24));
      for (final row in live) {
        final status = row['status'] as String? ?? '';
        final at = DateTime.tryParse(row['created_at'] as String? ?? '');
        if (status == 'pending' && at != null && at.isBefore(stuckBefore)) {
          s.stuckOrders++;
        }
        switch (status) {
          case 'pending':
            s.pending++;
          case 'confirmed':
            s.confirmed++;
          case 'preparing':
            s.preparing++;
          case 'ready_for_pickup':
            s.ready++;
          case 'out_for_delivery':
            s.outForDelivery++;
        }
      }

      s.customers = await client
          .from('profiles')
          .count()
          .eq('role', 'customer');
      s.sellers = await client.from('profiles').count().eq('role', 'seller');
      s.riders = await client.from('profiles').count().eq('role', 'delivery');
      s.sellersApproved = await client
          .from('sellers')
          .count()
          .eq('status', 'APPROVED');
      s.ridersOnline = await client
          .from('delivery_partners')
          .count()
          .eq('is_online', true)
          .eq('status', 'APPROVED');
      s.products = await client.from('products').count();
      s.productsActive = await client
          .from('products')
          .count()
          .eq('is_active', true);
      s.outOfStock = await client
          .from('products')
          .count()
          .eq('is_active', true)
          .lte('stock', 0);

      s.sellerApplications = await client
          .from('sellers')
          .count()
          .inFilter('status', _applicationStatuses);
      s.riderApplications = await client
          .from('delivery_partners')
          .count()
          .inFilter('status', _applicationStatuses);
      s.pendingPayouts = await client
          .from('payout_requests')
          .count()
          .eq('status', 'pending');
      s.pendingReturns = await client
          .from('return_requests')
          .count()
          .eq('status', 'pending');
      s.openIssues = await client
          .from('order_issues')
          .count()
          .eq('status', 'open');
      s.pendingBoosts = await client
          .from('sponsored_slots')
          .count()
          .eq('status', 'PENDING');
      final unread = await client
          .from('support_messages')
          .select('thread_id, sender_id')
          .isFilter('read_at', null);
      s.unreadChats = {
        for (final m in unread)
          if (m['sender_id'] == m['thread_id']) m['thread_id'],
      }.length;

      final recent = await client
          .from('orders')
          .select('id, status, total_amount, created_at, payment_method')
          .order('created_at', ascending: false)
          .limit(5);
      s.recentOrders = List<Map<String, dynamic>>.from(recent);

      safeSetState(() => _data = s);
    } catch (e) {
      debugPrint('admin dashboard load failed: $e');
      safeSetState(() => _loadFailed = true);
    }
    safeSetState(() => _isLoading = false);
  }

  Future<void> _openStoreEditor() async {
    final editMode = context.read<EditModeProvider>()..set(false);
    MainShell.tab.value = MainShell.home;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MainShell()),
    );
    editMode.set(false);
  }

  void _goToTab(int index) {
    if (index == 0) return;
    final screen = index == 1
        ? const AdminUsersScreen()
        : const AdminModerationScreen();
    _open(screen);
  }

  void _open(Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    ).then((_) => _load());
  }

  Future<void> _logout(AuthProvider auth) async {
    await auth.signOut();
    if (!mounted) return;
    unawaited(
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = context.watch<AuthProvider>();
    final tokens = context.tokens;
    final d = _data;

    return Scaffold(
      backgroundColor: tokens.surface,
      extendBody: true,
      appBar: GradientAppBar(
        title: Text(
          l10n.adminDashTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.appBarTitle.copyWith(color: tokens.textPrimary),
        ),
        centerTitle: true,
        actions: [
          const NotificationBell(),
          const SizedBox(width: 4),
          Pressable(
            child: IconButton(
              icon: const Icon(Iconsax.logout_copy),
              tooltip: l10n.commonLogout,
              onPressed: () => _logout(auth),
            ),
          ),
        ],
      ),
      bottomNavigationBar: RoleBottomNav(
        currentIndex: 0,
        onTap: _goToTab,
        items: [
          (
            outline: Iconsax.home_copy,
            filled: Iconsax.home_1_copy,
            label: l10n.adminDashNavHome,
          ),
          (
            outline: Iconsax.people_copy,
            filled: Iconsax.people_copy,
            label: l10n.adminDashNavUsers,
          ),
          (
            outline: Iconsax.shield_tick_copy,
            filled: Iconsax.shield_tick_copy,
            label: l10n.adminDashNavModeration,
          ),
        ],
      ),
      body: RoleBody(
        loading: _isLoading,
        loadingMessage: l10n.adminDashLoading,
        failed: _loadFailed,
        errorTitle: l10n.adminDashLoadFailed,
        onRetry: _load,
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
            children: [
              _TodayCard(data: d, name: auth.userName),
              const SizedBox(height: 14),
              _SectionHeader(
                title: l10n.adminDashLiveNow,
                trailing: l10n.adminDashActiveCount(d.liveOrders),
                actionLabel: l10n.adminDashMetricOrders,
                onAction: () => _open(const AdminOrdersScreen()),
              ),
              const SizedBox(height: 10),
              _PipelineStrip(
                data: d,
                onTap: () => _open(const AdminOrdersScreen()),
              ),
              const SizedBox(height: 20),
              _SectionHeader(
                title: l10n.adminDashNeedsAction,
                trailing: d.actionItems == 0 ? null : '${d.actionItems}',
                actionLabel: l10n.adminModerationTitle,
                onAction: () => _open(const AdminModerationScreen()),
              ),
              const SizedBox(height: 10),
              _ActionQueue(data: d, onOpen: _open),
              const SizedBox(height: 20),
              _SectionHeader(
                title: l10n.adminDashThisWeek,
                trailing: l10n.adminDashOrdersCount(d.weekOrdersTotal),
              ),
              const SizedBox(height: 10),
              _WeekSalesCard(data: d),
              const SizedBox(height: 20),
              _SectionHeader(title: l10n.adminDashMarketplace),
              const SizedBox(height: 10),
              _MarketplaceGrid(
                data: d,
                onPeople: () => _open(const AdminUsersScreen()),
                onApprovals: () => _open(const AdminApprovalsScreen()),
              ),
              if (d.topSellers.isNotEmpty) ...[
                const SizedBox(height: 20),
                _SectionHeader(title: l10n.adminDashTopSellers),
                const SizedBox(height: 10),
                _TopSellersCard(sellers: d.topSellers),
              ],
              const SizedBox(height: 20),
              _SectionHeader(
                title: l10n.adminDashRecentOrders,
                actionLabel: l10n.commonViewAll,
                onAction: () => _open(const AdminOrdersScreen()),
              ),
              const SizedBox(height: 10),
              if (d.recentOrders.isEmpty)
                RoleEmptyNote(
                  icon: Iconsax.receipt_copy,
                  message: l10n.adminDashNoOrders,
                )
              else
                RoleCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < d.recentOrders.length; i++) ...[
                        if (i > 0) Divider(height: 1, color: tokens.border),
                        _RecentOrderRow(
                          order: d.recentOrders[i],
                          onTap: () => _open(const AdminOrdersScreen()),
                        ),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 20),
              _SectionHeader(title: l10n.adminDashManage),
              const SizedBox(height: 10),
              _ManageGrid(
                onOpen: _open,
                onStoreEditor: _openStoreEditor,
                pendingApprovals: d.sellerApplications + d.riderApplications,
                pendingPayouts: d.pendingPayouts,
                unreadChats: d.unreadChats,
              ),
              const SizedBox(height: 14),
              _StoreEditorCard(onOpen: _openStoreEditor),
            ],
          ),
        ),
      ),
    );
  }
}

String _compact(num n) {
  if (n >= 10000000) return '${(n / 10000000).toStringAsFixed(1)}Cr';
  if (n >= 100000) return '${(n / 100000).toStringAsFixed(1)}L';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
  return n.round().toString();
}

String _rupeesCompact(num amount) =>
    amount >= 1000 ? '₹${_compact(amount)}' : formatRupees(amount);

double? _change(num now, num before) {
  if (before == 0) return now == 0 ? 0.0 : null;
  return (now - before) / before * 100;
}

String _timeAgo(AppLocalizations l10n, String? iso) {
  final at = DateTime.tryParse(iso ?? '');
  if (at == null) return '';
  final diff = DateTime.now().difference(at.toLocal());
  if (diff.inMinutes < 1) return l10n.adminDashJustNow;
  if (diff.inHours < 1) return l10n.adminDashMinutesAgo(diff.inMinutes);
  if (diff.inDays < 1) return l10n.adminDashHoursAgo(diff.inHours);
  if (diff.inDays == 1) return l10n.adminDashYesterday;
  if (diff.inDays < 7) return l10n.adminDashDaysAgo(diff.inDays);
  return DateFormat('d MMM').format(at.toLocal());
}

Color _statusColor(BuildContext context, String status) {
  final tokens = context.tokens;
  switch (status) {
    case 'delivered':
      return tokens.success;
    case 'cancelled':
      return tokens.danger;
    case 'out_for_delivery':
      return const Color(0xFF0891B2);
    case 'ready_for_pickup':
      return const Color(0xFF7C3AED);
    case 'preparing':
      return const Color(0xFF2563EB);
    case 'confirmed':
      return const Color(0xFF0E7490);
    default:
      return tokens.primary;
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String? trailing;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _SectionHeader({
    required this.title,
    this.trailing,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.heading.copyWith(color: tokens.textPrimary),
          ),
        ),
        if (trailing != null)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Text(
              trailing!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.caption.copyWith(color: tokens.textSecondary),
            ),
          ),
        if (actionLabel != null && onAction != null)
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Pressable(
              child: TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  actionLabel!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.label.copyWith(
                    color: tokens.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Delta extends StatelessWidget {
  final double? change;

  final String? period;
  final bool onDark;

  final bool upIsGood;

  const _Delta({
    required this.change,
    this.period,
    this.onDark = false,
    this.upIsGood = true,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final c = change;
    if (c == null) {
      return Text(
        period == null
            ? l10n.adminDashNoDataShort
            : l10n.adminDashNoData(period!),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppType.caption.copyWith(
          color: onDark
              ? Colors.white.withValues(alpha: 0.7)
              : tokens.textSecondary,
          fontSize: 11,
        ),
      );
    }
    final flat = c.abs() < 0.5;
    final good = flat || (c > 0) == upIsGood;
    final Color color;
    if (onDark) {
      color = flat
          ? Colors.white.withValues(alpha: 0.75)
          : good
          ? const Color(0xFF86EFAC)
          : const Color(0xFFFCA5A5);
    } else {
      color = flat
          ? tokens.textSecondary
          : good
          ? tokens.success
          : tokens.danger;
    }
    final arrow = flat
        ? '—'
        : c > 0
        ? '▲'
        : '▼';
    final pct = c.abs().toStringAsFixed(0);
    final text = period == null
        ? (flat ? l10n.adminDashSameShort : l10n.adminDashPctChangeShort(pct))
        : (flat
              ? l10n.adminDashSame(period!)
              : l10n.adminDashPctChange(pct, period!));
    return Text(
      '$arrow $text',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppType.caption.copyWith(
        color: color,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  final _Snapshot data;
  final String name;

  const _TodayCard({required this.data, required this.name});

  String _greeting(AppLocalizations l10n, String firstName) {
    final h = DateTime.now().hour;
    if (h < 12) return l10n.adminDashGreetingMorning(firstName);
    if (h < 17) return l10n.adminDashGreetingAfternoon(firstName);
    return l10n.adminDashGreetingEvening(firstName);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final d = data;
    final date = DateFormat('EEE, d MMM').format(DateTime.now());
    final nonCancelled = d.todayOrders - d.todayCancelled;
    final aov = nonCancelled == 0 ? 0.0 : d.todayGmv / nonCancelled;
    final yNonCancelled = d.yesterdayOrders - d.yesterdayCancelled;
    final yAov = yNonCancelled == 0 ? 0.0 : d.yesterdayGmv / yNonCancelled;
    final cancelRate = d.todayOrders == 0
        ? 0.0
        : d.todayCancelled / d.todayOrders * 100;
    final yCancelRate = d.yesterdayOrders == 0
        ? 0.0
        : d.yesterdayCancelled / d.yesterdayOrders * 100;
    final firstName = name.trim().split(' ').first;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF14121A), Color(0xFF3A1D0A), Color(0xFF0B6B12)],
          stops: [0, 0.55, 1],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B6B12).withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _greeting(l10n, firstName),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ),
              Text(
                date,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.caption.copyWith(
                  color: Colors.white.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            l10n.adminDashTodaySales,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.caption.copyWith(
              color: Colors.white.withValues(alpha: 0.7),
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  formatRupees(d.todayGmv),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.display.copyWith(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                    height: 1.1,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _Delta(
                  change: _change(d.todayGmv, d.yesterdayGmv),
                  period: l10n.adminDashVsYesterday,
                  onDark: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            ),
            child: Row(
              children: [
                _HeroMetric(
                  label: l10n.adminDashMetricOrders,
                  value: '${d.todayOrders}',
                  change: _change(d.todayOrders, d.yesterdayOrders),
                ),
                _heroDivider(),
                _HeroMetric(
                  label: l10n.adminDashMetricBasket,
                  value: _rupeesCompact(aov),
                  change: _change(aov, yAov),
                ),
                _heroDivider(),
                _HeroMetric(
                  label: l10n.adminDashMetricCancelled,
                  value: '${cancelRate.toStringAsFixed(0)}%',
                  change: yCancelRate == 0 && cancelRate == 0
                      ? 0.0
                      : cancelRate - yCancelRate,
                  changeIsPoints: true,
                  upIsGood: false,
                ),
                _heroDivider(),
                _HeroMetric(
                  label: l10n.adminDashMetricDelivered,
                  value: '${d.todayDelivered}',
                  caption: l10n.adminDashOfToday(d.todayOrders),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroDivider() => Container(
    width: 1,
    height: 34,
    color: Colors.white.withValues(alpha: 0.14),
  );
}

class _HeroMetric extends StatelessWidget {
  final String label;
  final String value;
  final double? change;
  final bool changeIsPoints;
  final bool upIsGood;
  final String? caption;

  const _HeroMetric({
    required this.label,
    required this.value,
    this.change,
    this.changeIsPoints = false,
    this.upIsGood = true,
    this.caption,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget foot;
    if (caption != null) {
      foot = Text(
        caption!,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppType.caption.copyWith(
          color: Colors.white.withValues(alpha: 0.7),
          fontSize: 10.5,
        ),
      );
    } else if (changeIsPoints) {
      final c = change ?? 0;
      final flat = c.abs() < 0.5;
      final good = flat || (c > 0) == upIsGood;
      foot = Text(
        flat
            ? '— ${l10n.adminDashSameShort}'
            : '${c > 0 ? '▲' : '▼'} ${l10n.adminDashPtsChange(c.abs().toStringAsFixed(0))}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppType.caption.copyWith(
          color: flat
              ? Colors.white.withValues(alpha: 0.75)
              : good
              ? const Color(0xFF86EFAC)
              : const Color(0xFFFCA5A5),
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        ),
      );
    } else {
      foot = _Delta(change: change, onDark: true, upIsGood: upIsGood);
    }
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.heading.copyWith(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.caption.copyWith(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 2),
          foot,
        ],
      ),
    );
  }
}

class _PipelineStrip extends StatelessWidget {
  final _Snapshot data;
  final VoidCallback onTap;

  const _PipelineStrip({required this.data, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final d = data;
    final stages = <(String, int, Color)>[
      (l10n.adminDashStageNew, d.pending, _statusColor(context, 'pending')),
      (
        l10n.adminDashStageConfirmed,
        d.confirmed,
        _statusColor(context, 'confirmed'),
      ),
      (
        l10n.adminDashStagePreparing,
        d.preparing,
        _statusColor(context, 'preparing'),
      ),
      (
        l10n.adminDashStageReady,
        d.ready,
        _statusColor(context, 'ready_for_pickup'),
      ),
      (
        l10n.adminDashStageOnTheWay,
        d.outForDelivery,
        _statusColor(context, 'out_for_delivery'),
      ),
    ];
    return RoleCard(
      padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
      child: Column(
        children: [
          Row(
            children: [
              for (var i = 0; i < stages.length; i++) ...[
                Expanded(
                  child: Pressable(
                    onPressed: onTap,
                    child: Column(
                      children: [
                        Text(
                          '${stages[i].$2}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.heading.copyWith(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: stages[i].$2 == 0
                                ? tokens.textSecondary
                                : stages[i].$3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          stages[i].$1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: AppType.caption.copyWith(
                            color: tokens.textSecondary,
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (i < stages.length - 1)
                  Icon(Iconsax.arrow_right_3_copy, size: 12, color: tokens.border),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Divider(height: 1, color: tokens.border),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: d.ridersOnline > 0 ? tokens.success : tokens.border,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.adminDashRidersOnline(d.ridersOnline, d.riders),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.caption.copyWith(color: tokens.textPrimary),
                  ),
                ),
                if (d.stuckOrders > 0)
                  RoleStatusChip(
                    label: l10n.adminDashStuckChip(d.stuckOrders),
                    color: tokens.danger,
                  )
                else
                  Text(
                    l10n.adminDashDeliveredToday(d.todayDelivered),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.caption.copyWith(
                      color: tokens.textSecondary,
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

class _QueueItem {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final int count;
  final Widget Function() screen;

  const _QueueItem({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.count,
    required this.screen,
  });
}

class _ActionQueue extends StatelessWidget {
  final _Snapshot data;
  final void Function(Widget screen) onOpen;

  const _ActionQueue({required this.data, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final d = data;
    final items = <_QueueItem>[
      _QueueItem(
        icon: Iconsax.shop_add_copy,
        color: const Color(0xFF0B6B12),
        title: l10n.adminDashQueueSellerApps,
        subtitle: l10n.adminDashQueueSellerAppsSub,
        count: d.sellerApplications,
        screen: () => const AdminApprovalsScreen(),
      ),
      _QueueItem(
        icon: Iconsax.truck_fast_copy,
        color: const Color(0xFF2F6FC9),
        title: l10n.adminDashQueueRiderApps,
        subtitle: l10n.adminDashQueueRiderAppsSub,
        count: d.riderApplications,
        screen: () => const AdminApprovalsScreen(initialTab: 1),
      ),
      _QueueItem(
        icon: Iconsax.wallet_3_copy,
        color: tokens.success,
        title: l10n.adminDashQueuePayouts,
        subtitle: l10n.adminDashQueuePayoutsSub,
        count: d.pendingPayouts,
        screen: () => const AdminPayoutsScreen(),
      ),
      _QueueItem(
        icon: Iconsax.timer_pause_copy,
        color: tokens.danger,
        title: l10n.adminDashQueueStuck,
        subtitle: l10n.adminDashQueueStuckSub,
        count: d.stuckOrders,
        screen: () => const AdminOrdersScreen(),
      ),
      _QueueItem(
        icon: Iconsax.warning_2_copy,
        color: const Color(0xFFE53935),
        title: l10n.adminDashQueueIssues,
        subtitle: l10n.adminDashQueueIssuesSub,
        count: d.openIssues,
        screen: () => const AdminOrderIssuesScreen(),
      ),
      _QueueItem(
        icon: Iconsax.undo_copy,
        color: const Color(0xFF0E9F18),
        title: l10n.adminDashQueueReturns,
        subtitle: l10n.adminDashQueueReturnsSub,
        count: d.pendingReturns,
        screen: () => const AdminReturnRequestsScreen(),
      ),
      _QueueItem(
        icon: Iconsax.messages_2_copy,
        color: const Color(0xFF0891B2),
        title: l10n.adminDashQueueSupport,
        subtitle: l10n.adminDashQueueSupportSub,
        count: d.unreadChats,
        screen: () => const AdminSupportScreen(),
      ),
      _QueueItem(
        icon: Iconsax.box_remove_copy,
        color: const Color(0xFF7C3AED),
        title: l10n.adminDashQueueOutOfStock,
        subtitle: l10n.adminDashQueueOutOfStockSub,
        count: d.outOfStock,
        screen: () => const AdminRiskAlertsScreen(),
      ),
      _QueueItem(
        icon: Iconsax.chart_2_copy,
        color: const Color(0xFF879BA5),
        title: l10n.adminDashQueueBoosts,
        subtitle: l10n.adminDashQueueBoostsSub,
        count: d.pendingBoosts,
        screen: () => const AdminSponsoredSlotsScreen(),
      ),
    ].where((i) => i.count > 0).toList();

    if (items.isEmpty) {
      return RoleCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: tokens.success.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(Iconsax.tick_circle_copy, color: tokens.success, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.adminDashAllClear,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.bodyBold.copyWith(color: tokens.textPrimary),
                  ),
                  Text(
                    l10n.adminDashAllClearBody,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.caption.copyWith(
                      color: tokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return RoleCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) Divider(height: 1, color: tokens.border),
            Pressable(
              onPressed: () => onOpen(items[i].screen()),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: items[i].color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Icon(
                        items[i].icon,
                        color: items[i].color,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            items[i].title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.bodyBold.copyWith(
                              color: tokens.textPrimary,
                            ),
                          ),
                          Text(
                            items[i].subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.caption.copyWith(
                              color: tokens.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      constraints: const BoxConstraints(minWidth: 28),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: items[i].color,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        '${items[i].count}',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.caption.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Iconsax.arrow_right_3_copy,
                      size: 16,
                      color: tokens.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WeekSalesCard extends StatelessWidget {
  final _Snapshot data;

  const _WeekSalesCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final d = data;
    final peak = d.weekRevenue.fold<double>(0, (a, b) => a > b ? a : b);
    final start = DateUtils.dateOnly(DateTime.now())
        .subtract(const Duration(days: 6));
    final bestIndex = peak == 0 ? -1 : d.weekRevenue.indexOf(peak);

    return RoleCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatRupees(d.weekRevenueTotal),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.display.copyWith(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    _Delta(
                      change: _change(
                        d.weekRevenueTotal,
                        d.previousWeekRevenue,
                      ),
                      period: l10n.adminDashVsLastWeek,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    l10n.adminDashWeekSales,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.caption.copyWith(
                      color: tokens.textSecondary,
                    ),
                  ),
                  Text(
                    l10n.adminDashExclCancelled,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.caption.copyWith(
                      color: tokens.textSecondary,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 92,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            d.weekOrders[i] == 0 ? '' : '${d.weekOrders[i]}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.caption.copyWith(
                              fontSize: 9.5,
                              color: tokens.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Expanded(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: FractionallySizedBox(
                                heightFactor: peak == 0
                                    ? 0.06
                                    : (d.weekRevenue[i] / peak)
                                          .clamp(0.06, 1.0)
                                          .toDouble(),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: d.weekRevenue[i] == 0
                                        ? tokens.border
                                        : i == bestIndex
                                        ? tokens.primary
                                        : tokens.primary.withValues(
                                            alpha: 0.45,
                                          ),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            DateFormat('E')
                                .format(start.add(Duration(days: i)))
                                .substring(0, 1),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.caption.copyWith(
                              fontSize: 10,
                              fontWeight: i == 6
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: i == 6
                                  ? tokens.textPrimary
                                  : tokens.textSecondary,
                            ),
                          ),
                        ],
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

class _MarketplaceGrid extends StatelessWidget {
  final _Snapshot data;
  final VoidCallback onPeople;
  final VoidCallback onApprovals;

  const _MarketplaceGrid({
    required this.data,
    required this.onPeople,
    required this.onApprovals,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final d = data;
    final tiles = <Widget>[
      Pressable(
        onPressed: onPeople,
        child: RoleStatCard(
          label: l10n.adminDashCustomers,
          value: _compact(d.customers),
          icon: Iconsax.profile_2user_copy,
          color: const Color(0xFF2F6FC9),
          trend: l10n.adminDashSignedUp,
        ),
      ),
      Pressable(
        onPressed: onApprovals,
        child: RoleStatCard(
          label: l10n.adminDashSellers,
          value: _compact(d.sellersApproved),
          icon: Iconsax.shop_copy,
          color: const Color(0xFF0B6B12),
          trend: d.sellerApplications > 0
              ? l10n.adminDashAwaitingApproval(d.sellerApplications)
              : l10n.adminDashOfRegistered(d.sellers),
          trendPositive: d.sellerApplications == 0,
        ),
      ),
      Pressable(
        onPressed: onApprovals,
        child: RoleStatCard(
          label: l10n.adminDashRiders,
          value: _compact(d.riders),
          icon: Iconsax.truck_copy,
          color: const Color(0xFF43A047),
          trend: d.riderApplications > 0
              ? l10n.adminDashAwaitingApproval(d.riderApplications)
              : l10n.adminDashOnlineNow(d.ridersOnline),
          trendPositive: d.riderApplications == 0,
        ),
      ),
      RoleStatCard(
        label: l10n.adminDashProducts,
        value: _compact(d.productsActive),
        icon: Iconsax.box_copy,
        color: const Color(0xFF7C3AED),
        trend: d.outOfStock > 0
            ? l10n.adminDashOutOfStockCount(d.outOfStock)
            : l10n.adminDashOfListed(d.products),
        trendPositive: d.outOfStock == 0,
      ),
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.7,
      children: tiles,
    );
  }
}

class _TopSellersCard extends StatelessWidget {
  final List<_TopSeller> sellers;

  const _TopSellersCard({required this.sellers});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final peak = sellers.first.revenue == 0 ? 1.0 : sellers.first.revenue;
    const medals = [Color(0xFFD4A017), Color(0xFF9AA5B1), Color(0xFFB87333)];
    return RoleCard(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Column(
        children: [
          for (var i = 0; i < sellers.length; i++) ...[
            if (i > 0) Divider(height: 1, color: tokens.border),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: medals[i].withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.caption.copyWith(
                        color: medals[i],
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sellers[i].name.isEmpty
                              ? l10n.adminDashSellerFallback(
                                  sellers[i].id.length > 6
                                      ? sellers[i].id.substring(0, 6)
                                      : sellers[i].id,
                                )
                              : sellers[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.bodyBold.copyWith(
                            color: tokens.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: (sellers[i].revenue / peak).clamp(0.02, 1.0),
                            minHeight: 5,
                            backgroundColor: tokens.border,
                            color: tokens.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatRupees(sellers[i].revenue),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.bodyBold.copyWith(
                          color: tokens.textPrimary,
                        ),
                      ),
                      Text(
                        l10n.adminDashOrdersCount(sellers[i].orders),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.caption.copyWith(
                          color: tokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RecentOrderRow extends StatelessWidget {
  final Map<String, dynamic> order;
  final VoidCallback onTap;

  const _RecentOrderRow({required this.order, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final l10n = AppLocalizations.of(context);
    final id = order['id'].toString();
    final status = order['status'] as String? ?? '';
    final color = _statusColor(context, status);
    final method = (order['payment_method'] as String? ?? '').toUpperCase();
    return Pressable(
      onPressed: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 36,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.adminDashOrderNumber(
                      id.length > 8 ? id.substring(0, 8) : id,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.bodyBold.copyWith(color: tokens.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      _timeAgo(l10n, order['created_at'] as String?),
                      if (method.isNotEmpty) method,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.caption.copyWith(
                      color: tokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatRupees((order['total_amount'] as num?) ?? 0),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.bodyBold.copyWith(color: tokens.textPrimary),
                ),
                const SizedBox(height: 3),
                RoleStatusChip(
                  label: RoleStatusChip.titled(status.replaceAll('_', ' ')),
                  color: color,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ManageGrid extends StatelessWidget {
  final void Function(Widget screen) onOpen;
  final VoidCallback onStoreEditor;
  final int pendingApprovals;
  final int pendingPayouts;
  final int unreadChats;

  const _ManageGrid({
    required this.onOpen,
    required this.onStoreEditor,
    required this.pendingApprovals,
    required this.pendingPayouts,
    required this.unreadChats,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final tiles = <_ManageTile>[
      _ManageTile(
        icon: Iconsax.receipt_2_copy,
        label: l10n.adminDashTileOrders,
        color: const Color(0xFF0B6B12),
        onTap: () => onOpen(const AdminOrdersScreen()),
      ),
      _ManageTile(
        icon: Iconsax.verify_copy,
        label: l10n.adminDashTileApprovals,
        color: const Color(0xFF2563EB),
        badge: pendingApprovals,
        onTap: () => onOpen(const AdminApprovalsScreen()),
      ),
      _ManageTile(
        icon: Iconsax.people_copy,
        label: l10n.adminDashNavUsers,
        color: const Color(0xFF2F6FC9),
        onTap: () => onOpen(const AdminUsersScreen()),
      ),
      _ManageTile(
        icon: Iconsax.wallet_3_copy,
        label: l10n.adminDashTilePayouts,
        color: const Color(0xFF43A047),
        badge: pendingPayouts,
        onTap: () => onOpen(const AdminPayoutsScreen()),
      ),
      _ManageTile(
        icon: Iconsax.category_copy,
        label: l10n.adminCategoriesTitle,
        color: const Color(0xFF7C3AED),
        onTap: () => onOpen(const AdminCategoriesScreen()),
      ),
      _ManageTile(
        icon: Iconsax.image_copy,
        label: l10n.adminBannersTitle,
        color: const Color(0xFF0E9F18),
        onTap: () => onOpen(const AdminBannersScreen()),
      ),
      _ManageTile(
        icon: Iconsax.messages_2_copy,
        label: l10n.adminDashTileSupport,
        color: const Color(0xFF0891B2),
        badge: unreadChats,
        onTap: () => onOpen(const AdminSupportScreen()),
      ),
      _ManageTile(
        icon: Iconsax.shield_tick_copy,
        label: l10n.adminDashNavModeration,
        color: const Color(0xFFE53935),
        onTap: () => onOpen(const AdminModerationScreen()),
      ),
      _ManageTile(
        icon: Iconsax.activity_copy,
        label: l10n.adminDashTileReliability,
        color: const Color(0xFF0E7490),
        onTap: () => onOpen(const AdminReliabilityScreen()),
      ),
      _ManageTile(
        icon: Iconsax.danger_copy,
        label: l10n.adminDashTileRisk,
        color: const Color(0xFFDC2626),
        onTap: () => onOpen(const AdminRiskAlertsScreen()),
      ),
      _ManageTile(
        icon: Iconsax.magicpen_copy,
        label: l10n.adminDashTileImageTools,
        color: const Color(0xFF879BA5),
        onTap: () => onOpen(const AdminBgRemovalScreen()),
      ),
      _ManageTile(
        icon: Iconsax.cpu_copy,
        label: l10n.adminDashTileModules,
        color: const Color(0xFF475569),
        onTap: () => onOpen(const AdminModulesHubScreen()),
      ),
      _ManageTile(
        icon: Iconsax.edit_copy,
        label: l10n.adminDashTileStoreEditor,
        color: tokens.primary,
        onTap: onStoreEditor,
      ),
    ];
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 0.92,
      children: tiles,
    );
  }
}

class _ManageTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final int badge;
  final VoidCallback onTap;

  const _ManageTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.badge = 0,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Pressable(
      onPressed: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: tokens.card,
          borderRadius: AppRadius.card,
          border: Border.all(color: tokens.border),
        ),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                if (badge > 0)
                  Positioned(
                    top: -6,
                    right: -8,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 18),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.danger,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(color: tokens.card, width: 1.5),
                      ),
                      child: Text(
                        badge > 99 ? '99+' : '$badge',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.caption.copyWith(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.caption.copyWith(
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
                fontSize: 10.5,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoreEditorCard extends StatelessWidget {
  final VoidCallback onOpen;

  const _StoreEditorCard({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    return Pressable(
      onPressed: onOpen,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: tokens.card,
          borderRadius: AppRadius.card,
          border: Border.all(color: tokens.primary.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tokens.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(Iconsax.edit_copy, color: tokens.primary, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.adminDashEditorTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.bodyBold.copyWith(color: tokens.textPrimary),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    l10n.adminDashEditorBody,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.caption.copyWith(
                      color: tokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Iconsax.arrow_right_3_copy, size: 18, color: tokens.textSecondary),
          ],
        ),
      ),
    );
  }
}
