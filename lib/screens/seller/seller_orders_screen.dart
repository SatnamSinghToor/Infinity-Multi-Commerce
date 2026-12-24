// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for seller orders screen.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../services/firebase_service.dart';
import '../../utils/constants.dart';
import '../../utils/format.dart';
import '../../utils/safe_state.dart';
import '../../widgets/live_entrance.dart';
import '../../widgets/role_common.dart';

import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../../widgets/pressable.dart';
import '../../utils/tokens.dart';

class SellerOrdersScreen extends StatefulWidget {
  const SellerOrdersScreen({super.key});

  @override
  State<SellerOrdersScreen> createState() => _SellerOrdersScreenState();
}

class _SellerOrdersScreenState extends State<SellerOrdersScreen> {
  static const _activeStatuses = [
    'pending',
    'confirmed',
    'preparing',
    'ready_for_pickup',
    'out_for_delivery',
  ];

  bool _isLoading = true;

  bool _loadFailed = false;

  String _filter = 'active';

  final _searchController = TextEditingController();
  String _query = '';

  DateTimeRange? _range;
  List<Map<String, dynamic>> _orders = [];
  final Set<String> _updatingIds = {};

  final Set<String> _seenIds = {};

  StreamSubscription<List<Map<String, dynamic>>>? _watch;
  Timer? _reloadDebounce;

  @override
  void initState() {
    super.initState();
    _load();
    _watchLive();
  }

  void _watchLive() {
    final userId = context.read<AuthProvider>().userId;
    if (userId.isEmpty) return;
    _watch = FirebaseService.client
        .from('orders')
        .stream(primaryKey: ['id'])
        .eq('seller_id', userId)
        .listen((_) {
          _reloadDebounce?.cancel();
          _reloadDebounce = Timer(
            const Duration(milliseconds: 400),
            () => _load(silent: true),
          );
        }, onError: (Object e) => debugPrint('Seller orders watch failed: $e'));
  }

  @override
  void dispose() {
    _watch?.cancel();
    _reloadDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    final userId = context.read<AuthProvider>().userId;
    safeSetState(() {
      if (!silent) _isLoading = true;
      _loadFailed = false;
    });
    try {
      final rows = await FirebaseService.client
          .from('orders')
          .select(
            'id, status, total_amount, delivery_address, created_at, '
            'order_items(quantity, product_name)',
          )
          .eq('seller_id', userId)
          .order('created_at', ascending: false);
      safeSetState(() => _orders = List<Map<String, dynamic>>.from(rows));
    } catch (_) {
      if (!silent) safeSetState(() => _loadFailed = true);
    }
    if (!silent) safeSetState(() => _isLoading = false);
  }

  String? _nextStatus(String status) {
    switch (status) {
      case 'pending':
        return 'confirmed';
      case 'confirmed':
        return 'preparing';
      case 'preparing':
        return 'ready_for_pickup';
      default:
        return null;
    }
  }

  String _nextActionLabel(String status, AppLocalizations l10n) {
    switch (status) {
      case 'pending':
        return l10n.sellerOrdersConfirm;
      case 'confirmed':
        return l10n.sellerOrdersPreparing;
      case 'preparing':
        return l10n.sellerOrdersReady;
      default:
        return '';
    }
  }

  Future<void> _updateStatus(String orderId, String newStatus) async {
    safeSetState(() => _updatingIds.add(orderId));
    try {
      await FirebaseService.client
          .from('orders')
          .update({'status': newStatus})
          .eq('id', orderId);

      await _load(silent: true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).sellerOrdersUpdateFailed,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      }
    } finally {
      if (mounted) safeSetState(() => _updatingIds.remove(orderId));
    }
  }

  Future<void> _confirmCancel(String orderId) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.sellerOrdersCancelTitle),
        content: Text(l10n.sellerOrdersCancelBody),
        actions: [
          Pressable(
            child: TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                l10n.sellerOrdersNo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          Pressable(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppConstants.dangerColor,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                l10n.sellerOrdersCancelConfirm,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) await _updateStatus(orderId, 'cancelled');
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'delivered':
        return AppConstants.successColor;
      case 'cancelled':
        return AppConstants.dangerColor;
      case 'out_for_delivery':
      case 'ready_for_pickup':
        return AppConstants.primaryColor;
      default:
        return Colors.orange;
    }
  }

  static const _steps = [
    'pending',
    'confirmed',
    'preparing',
    'ready_for_pickup',
    'out_for_delivery',
    'delivered',
  ];

  String _leadName(List items, AppLocalizations l10n) {
    final first = items.isEmpty
        ? l10n.sellerOrdersItemFallback
        : (items.first['product_name'] as String? ??
              l10n.sellerOrdersItemFallback);
    final rest = items.length - 1;
    return rest > 0
        ? l10n
              .sellerOrdersMoreItems(rest)
              .replaceFirst(RegExp(r'^\+'), '$first + ')
        : first;
  }

  String _ago(AppLocalizations l10n, String? iso) {
    final at = DateTime.tryParse(iso ?? '')?.toLocal();
    if (at == null) return '';
    final d = DateTime.now().difference(at);
    if (d.inMinutes < 1) return l10n.sellerOrdersJustNow;
    if (d.inMinutes < 60) return l10n.sellerOrdersMinutesAgo(d.inMinutes);
    if (d.inHours < 24) return l10n.sellerOrdersHoursAgo(d.inHours);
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
    return '${at.day} ${months[at.month - 1]}';
  }

  String? _waitingNote(String status, AppLocalizations l10n) {
    switch (status) {
      case 'ready_for_pickup':
        return l10n.sellerOrdersWaitingPickup;
      case 'out_for_delivery':
        return l10n.sellerOrdersOnTheWay;
      default:
        return null;
    }
  }

  Widget _progress(String status) {
    final at = _steps.indexOf(status);
    if (at < 0) return const SizedBox.shrink();
    return Row(
      children: [
        for (var i = 0; i < _steps.length; i++) ...[
          Expanded(
            child: Container(
              height: 4,
              decoration: BoxDecoration(
                color: i <= at ? _statusColor(status) : const Color(0xFFEFEFEF),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          if (i < _steps.length - 1) const SizedBox(width: 3),
        ],
      ],
    );
  }

  List<Map<String, dynamic>> _visible() {
    final q = _query.trim().toLowerCase();
    return _orders.where((o) {
      final status = o['status'] as String? ?? 'pending';
      if (_filter == 'active' && !_activeStatuses.contains(status)) {
        return false;
      }
      if (_filter != 'active' && _filter != 'all' && status != _filter) {
        return false;
      }
      if (_range != null) {
        final at = DateTime.tryParse(o['created_at'] as String? ?? '');
        if (at == null) return false;
        final day = DateUtils.dateOnly(at.toLocal());
        if (day.isBefore(_range!.start) || day.isAfter(_range!.end)) {
          return false;
        }
      }
      if (q.isEmpty) return true;
      final items = (o['order_items'] as List?) ?? const [];
      return (o['id'] as String).toLowerCase().startsWith(q) ||
          ((o['delivery_address'] as String?) ?? '').toLowerCase().contains(
            q,
          ) ||
          items.any(
            (i) => ((i['product_name'] as String?) ?? '')
                .toLowerCase()
                .contains(q),
          );
    }).toList();
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      initialDateRange: _range,
    );
    if (picked != null) safeSetState(() => _range = picked);
  }

  String _rangeLabel(DateTimeRange r) {
    String d(DateTime t) => '${t.day}/${t.month}';
    return '${d(r.start)} – ${d(r.end)}';
  }

  Widget _filters(AppLocalizations l10n) {
    int count(String f) => _orders.where((o) {
      final status = o['status'] as String? ?? 'pending';
      if (f == 'all') return true;
      if (f == 'active') return _activeStatuses.contains(status);
      return status == f;
    }).length;
    final chips = <(String, String)>[
      ('active', l10n.sellerOrdersChipActive),
      ('all', l10n.sellerOrdersChipAll),
      for (final st in [..._steps, 'cancelled']) (st, _statusLabel(st)),
    ];
    return Column(
      children: [
        if (count('pending') > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Material(
              color: const Color(0xFFFFF5E8),
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => safeSetState(() => _filter = 'pending'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Iconsax.notification_copy,
                        color: Color(0xFFB66A12),
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          count('pending') == 1
                              ? '1 new order needs your attention'
                              : '${count('pending')} new orders need your attention',
                          style: const TextStyle(
                            color: Color(0xFF75440B),
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const Icon(
                        Iconsax.arrow_right_3_copy,
                        color: Color(0xFFB66A12),
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            count('pending') > 0 ? 8 : 12,
            16,
            6,
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) => safeSetState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: l10n.sellerOrdersSearchHint,
                    prefixIcon: const Icon(Iconsax.search_normal_1_copy, size: 20),
                    isDense: true,
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Iconsax.close_circle_copy, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              safeSetState(() => _query = '');
                            },
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Pressable(
                child: OutlinedButton.icon(
                  onPressed: _pickRange,
                  icon: const Icon(Iconsax.calendar_1_copy, size: 18),
                  label: Text(
                    _range == null
                        ? l10n.sellerOrdersDates
                        : _rangeLabel(_range!),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    foregroundColor: AppConstants.primaryColor,
                    side: BorderSide(
                      color: _range == null
                          ? const Color(0xFFE4E4E4)
                          : AppConstants.primaryColor,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.button),
                    ),
                  ),
                ),
              ),
              if (_range != null)
                IconButton(
                  tooltip: l10n.sellerOrdersClearDates,
                  onPressed: () => safeSetState(() => _range = null),
                  icon: const Icon(Iconsax.close_circle_copy, size: 20),
                ),
            ],
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            itemCount: chips.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final (key, label) = chips[i];
              final on = _filter == key;
              return Pressable(
                child: GestureDetector(
                  onTap: () => safeSetState(() => _filter = key),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: on ? AppConstants.primaryColor : Colors.white,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(
                        color: on
                            ? AppConstants.primaryColor
                            : const Color(0xFFE0E0E0),
                      ),
                    ),
                    child: Text(
                      '$label (${count(key)})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: on
                            ? Colors.white
                            : AppConstants.textPrimaryColor,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  String _statusLabel(String status) {
    return status
        .split('_')
        .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final visibleOrders = _visible();

    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      body: Column(
        children: [
          RolePageHeader(title: l10n.sellerOrdersTitle),
          Expanded(
            child: RoleBody(
              loading: _isLoading,
              loadingMessage: l10n.sellerOrdersLoading,
              failed: _loadFailed,
              errorTitle: l10n.sellerOrdersLoadFailed,
              onRetry: _load,
              child: Column(
                children: [
                  _filters(l10n),
                  Expanded(
                    child: visibleOrders.isEmpty
                        ? RoleEmpty(
                            icon: _orders.isEmpty
                                ? Iconsax.receipt_copy
                                : Iconsax.search_normal_1_copy,
                            title: _orders.isEmpty
                                ? l10n.sellerOrdersEmptyTitle
                                : l10n.sellerProductsNoMatches,
                            message: _orders.isEmpty
                                ? l10n.sellerOrdersEmptyBody
                                : l10n.sellerProductsNoMatchesBody,
                          )
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: visibleOrders.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: AppSpacing.listGap),
                              itemBuilder: (context, index) {
                                final o = visibleOrders[index];
                                final id = o['id'] as String;
                                final status =
                                    o['status'] as String? ?? 'pending';
                                final nextStatus = _nextStatus(status);
                                final isUpdating = _updatingIds.contains(id);
                                final items = (o['order_items'] as List?) ?? [];
                                final canCancel =
                                    status == 'pending' ||
                                    status == 'confirmed';
                                final units = items.fold<int>(
                                  0,
                                  (n, i) =>
                                      n +
                                      ((i['quantity'] as num?)?.toInt() ?? 0),
                                );
                                const shown = 3;
                                final waiting = _waitingNote(status, l10n);

                                return LiveEntrance(
                                  key: ValueKey(id),
                                  id: id,
                                  seen: _seenIds,
                                  child: Container(
                                    padding: const EdgeInsets.all(
                                      AppSpacing.lg,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: AppRadius.card,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    _leadName(items, l10n),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '${_ago(l10n, o['created_at'] as String?)}'
                                                    ' · ${l10n.sellerOrdersItemCount(units)}',
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color: AppConstants
                                                          .textSecondaryColor,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    l10n.sellerOrdersOrderNumber(
                                                      id.substring(0, 8),
                                                    ),
                                                    style: const TextStyle(
                                                      fontSize: 10.5,
                                                      color: AppConstants
                                                          .textSecondaryColor,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(
                                              width: AppSpacing.sm,
                                            ),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: _statusColor(status)
                                                    .withValues(alpha: 0.15),
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      AppRadius.pill,
                                                    ),
                                              ),
                                              child: Text(
                                                _statusLabel(status),
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: _statusColor(status),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: AppSpacing.sm),
                                        _progress(status),
                                        const SizedBox(height: AppSpacing.sm),
                                        for (final item in items.take(shown))
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 2,
                                            ),
                                            child: Text(
                                              '${item['product_name'] ?? l10n.sellerOrdersItemFallback}'
                                              ' × ${item['quantity']}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: AppConstants
                                                    .textSecondaryColor,
                                              ),
                                            ),
                                          ),
                                        if (items.length > shown)
                                          Text(
                                            l10n.sellerOrdersMoreItems(
                                              items.length - shown,
                                            ),
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: AppConstants
                                                  .textSecondaryColor,
                                            ),
                                          ),
                                        const SizedBox(height: AppSpacing.sm),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Icon(
                                              Iconsax.location_copy,
                                              size: 14,
                                              color: AppConstants
                                                  .textSecondaryColor,
                                            ),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                o['delivery_address']
                                                        as String? ??
                                                    '',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: AppConstants
                                                      .textSecondaryColor,
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: AppSpacing.sm),
                                        Text(
                                          formatRupees(
                                            (o['total_amount'] as num?) ?? 0,
                                          ),
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: AppConstants.primaryColor,
                                          ),
                                        ),
                                        if (waiting != null) ...[
                                          const SizedBox(height: AppSpacing.sm),
                                          Row(
                                            children: [
                                              const Icon(
                                                Iconsax.info_circle_copy,
                                                size: 14,
                                                color: AppConstants
                                                    .textSecondaryColor,
                                              ),
                                              const SizedBox(width: 4),
                                              Expanded(
                                                child: Text(
                                                  waiting,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: AppConstants
                                                        .textSecondaryColor,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                        if (nextStatus != null ||
                                            canCancel) ...[
                                          const SizedBox(height: 10),
                                          if (isUpdating)
                                            const Align(
                                              alignment: Alignment.centerRight,
                                              child: SizedBox(
                                                width: 20,
                                                height: 20,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                              ),
                                            )
                                          else
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.end,
                                              children: [
                                                if (canCancel)
                                                  Pressable(
                                                    child: OutlinedButton(
                                                      style:
                                                          OutlinedButton.styleFrom(
                                                            foregroundColor:
                                                                AppConstants
                                                                    .dangerColor,
                                                          ),
                                                      onPressed: () =>
                                                          _confirmCancel(id),
                                                      child: Text(
                                                        l10n.sellerOrdersCancel,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                  ),
                                                if (nextStatus != null) ...[
                                                  const SizedBox(width: 8),
                                                  Pressable(
                                                    child: ElevatedButton(
                                                      onPressed: () =>
                                                          _updateStatus(
                                                            id,
                                                            nextStatus,
                                                          ),
                                                      child: Text(
                                                        _nextActionLabel(
                                                          status,
                                                          l10n,
                                                        ),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
