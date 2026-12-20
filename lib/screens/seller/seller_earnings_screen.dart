// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for seller earnings screen.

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
import '../../widgets/pressable.dart';
import '../../widgets/role_common.dart';
import '../payouts_screen.dart';

class SellerEarningsScreen extends StatefulWidget {
  const SellerEarningsScreen({super.key});

  @override
  State<SellerEarningsScreen> createState() => _SellerEarningsScreenState();
}

class _SellerEarningsScreenState extends State<SellerEarningsScreen> {
  bool _isLoading = true;

  bool _loadFailed = false;
  List<Map<String, dynamic>> _orders = [];

  _Period _period = _Period.all;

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
      final rows = await SupabaseService.client
          .from('orders')
          .select(
            'id, total_amount, commission_amount, seller_payout, created_at',
          )
          .eq('seller_id', userId)
          .eq('status', 'delivered')
          .order('created_at', ascending: false);
      safeSetState(() => _orders = List<Map<String, dynamic>>.from(rows));
    } catch (_) {
      safeSetState(() => _loadFailed = true);
    }
    safeSetState(() => _isLoading = false);
  }

  List<Map<String, dynamic>> get _inPeriod {
    final now = DateTime.now();
    final from = switch (_period) {
      _Period.all => null,
      _Period.month => DateTime(now.year, now.month),
      _Period.week => now.subtract(const Duration(days: 7)),
    };
    if (from == null) return _orders;
    return _orders.where((o) {
      final at = DateTime.tryParse(o['created_at'] as String? ?? '');
      return at != null && !at.toLocal().isBefore(from);
    }).toList();
  }

  double get _monthPayout {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month);
    return _orders
        .where((o) {
          final at = DateTime.tryParse(o['created_at'] as String? ?? '');
          return at != null && !at.toLocal().isBefore(start);
        })
        .fold<double>(
          0,
          (sum, o) => sum + ((o['seller_payout'] as num?)?.toDouble() ?? 0),
        );
  }

  double _sum(List<Map<String, dynamic>> orders, String key) => orders
      .fold<double>(0, (sum, o) => sum + ((o[key] as num?)?.toDouble() ?? 0));

  static String _date(String? iso) {
    final at = DateTime.tryParse(iso ?? '')?.toLocal();
    if (at == null) return '';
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
    return '${at.day} ${months[at.month - 1]} ${at.year}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final orders = _inPeriod;
    final totalPayout = _sum(orders, 'seller_payout');
    final totalCommission = _sum(orders, 'commission_amount');
    final totalSales = _sum(orders, 'total_amount');

    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      body: Column(
        children: [
          Container(
            color: Colors.white,
            child: SafeArea(
              bottom: false,
              child: SizedBox(
                height: 60,
                child: Row(
                  children: [
                    if (Navigator.canPop(context))
                      IconButton(
                        icon: const Icon(Iconsax.arrow_left_copy),
                        onPressed: () => Navigator.maybePop(context),
                      )
                    else
                      const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        l10n.sellerEarningsTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: RoleBody(
              loading: _isLoading,
              loadingMessage: l10n.sellerEarningsLoading,
              failed: _loadFailed,
              errorTitle: l10n.sellerEarningsLoadFailed,
              onRetry: _load,
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        for (final p in _Period.values)
                          _PeriodPill(
                            label: switch (p) {
                              _Period.all => l10n.sellerEarningsAllTime,
                              _Period.month => l10n.sellerEarningsThisMonth,
                              _Period.week => l10n.sellerEarningsLast7Days,
                            },
                            selected: _period == p,
                            onTap: () => safeSetState(() => _period = p),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: AppRadius.card,
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 58,
                                height: 58,
                                decoration: BoxDecoration(
                                  color: AppConstants.primaryColor,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.lg,
                                  ),
                                ),
                                child: const Icon(
                                  Iconsax.trend_up_copy,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.sellerEarningsNetPayout,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        color: AppConstants.textSecondaryColor,
                                      ),
                                    ),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        formatRupees(totalPayout),
                                        maxLines: 1,
                                        style: const TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.w600,
                                        ),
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
                              const Icon(
                                Iconsax.receipt_2_copy,
                                color: AppConstants.textSecondaryColor,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  l10n.sellerEarningsFromOrders(orders.length),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 15.5),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.45,
                      children: [
                        _Tile(
                          icon: Iconsax.receipt_2_copy,
                          value: formatRupees(totalSales),
                          label: l10n.sellerEarningsTotalSales,
                        ),
                        _Tile(
                          icon: Iconsax.discount_shape_copy,
                          value: formatRupees(totalCommission),
                          label: l10n.sellerEarningsCommissionPaid,
                        ),
                        _Tile(
                          icon: Iconsax.chart_1_copy,
                          value: formatRupees(_monthPayout),
                          label: l10n.sellerEarningsThisMonth,
                        ),
                        _Tile(
                          icon: Iconsax.box_tick_copy,
                          value: '${orders.length}',
                          label: l10n.sellerEarningsDeliveredTile,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    SizedBox(
                      width: double.infinity,
                      height: AppControl.lg,
                      child: Pressable(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const PayoutsScreen(),
                            ),
                          ).then((_) => _load()),
                          icon: const Icon(Iconsax.wallet_3_copy, size: 18),
                          label: Text(
                            l10n.sellerEarningsPayouts,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppConstants.primaryColor,
                            side: const BorderSide(
                              color: AppConstants.primaryColor,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppRadius.button,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      l10n.sellerEarningsDeliveredOrders(orders.length),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (orders.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          borderRadius: AppRadius.card,
                        ),
                        child: Column(
                          children: [
                            const Icon(
                              Iconsax.wallet_money_copy,
                              size: 36,
                              color: AppConstants.primaryColor,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              _orders.isEmpty
                                  ? l10n.sellerEarningsEmpty
                                  : l10n.sellerEarningsEmptyPeriod,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l10n.sellerEarningsHowItWorks,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12.5,
                                height: 1.4,
                                color: AppConstants.textSecondaryColor,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      for (final o in orders)
                        Container(
                          margin: const EdgeInsets.only(
                            bottom: AppSpacing.listGap,
                          ),
                          padding: const EdgeInsets.all(AppSpacing.lg),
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
                                      l10n.sellerEarningsOrderNumber(
                                        (o['id'] as String).substring(0, 8),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _date(o['created_at'] as String?),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppConstants.textSecondaryColor,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      l10n.sellerEarningsBreakdown(
                                        formatRupees(
                                          (o['total_amount'] as num?) ?? 0,
                                        ),
                                        formatRupees(
                                          (o['commission_amount'] as num?) ?? 0,
                                        ),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: AppConstants.textSecondaryColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Text(
                                formatRupees((o['seller_payout'] as num?) ?? 0),
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppConstants.successColor,
                                ),
                              ),
                            ],
                          ),
                        ),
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

enum _Period { all, month, week }

class _PeriodPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PeriodPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AppConstants.primaryColor : Colors.white,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(
              color: selected
                  ? AppConstants.primaryColor
                  : const Color(0xFFE0E0E0),
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : AppConstants.textPrimaryColor,
            ),
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _Tile({required this.icon, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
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
                  fontSize: 13.5,
                  color: AppConstants.textSecondaryColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
