// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T09:00:00Z | Description: The rider's single-run screen: pickup, handover steps, items, cash and the slide actions.

import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/delivery_run_receipt.dart';
import '../../services/delivery_proof_service.dart';
import '../../services/supabase_service.dart';
import '../../utils/delivery_timeline.dart';
import '../../utils/format.dart';
import '../../utils/launch_actions.dart';
import '../../utils/safe_state.dart';
import '../../utils/tokens.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/pressable.dart';
import '../../widgets/role_common.dart';
import '../../widgets/run_stops.dart';
import '../../widgets/slide_to_confirm.dart';
import 'delivery_navigate_screen.dart';
import 'delivery_timeline_screen.dart';

/// What the run screen hands back to the list it was opened from.
class DeliveryRunResult {
  final bool changed;

  /// Set when the run was closed, so the caller can show the earnings screen.
  final DeliveryRunReceipt? receipt;

  const DeliveryRunResult({this.changed = false, this.receipt});
}

class DeliveryRunScreen extends StatefulWidget {
  final String orderId;

  const DeliveryRunScreen({super.key, required this.orderId});

  @override
  State<DeliveryRunScreen> createState() => _DeliveryRunScreenState();
}

class _DeliveryRunScreenState extends State<DeliveryRunScreen> {
  static const _columns =
      'id, status, total_amount, delivery_address, delivery_note, '
      'delivery_latitude, delivery_longitude, payment_method, delivery_fee, '
      'tip, seller_id, customer_id, created_at, delivered_at, '
      'order_items(quantity, product_name, variant_name, price)';

  bool _isLoading = true;
  bool _loadFailed = false;
  bool _busy = false;

  Map<String, dynamic>? _order;
  Map<String, dynamic>? _store;
  String? _customerPhone;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    safeSetState(() {
      if (!silent) _isLoading = true;
      _loadFailed = false;
    });
    try {
      final row = await SupabaseService.client
          .from('orders')
          .select(_columns)
          .eq('id', widget.orderId)
          .maybeSingle();
      Map<String, dynamic>? store;
      String? phone;
      if (row != null) {
        try {
          final sellerId = row['seller_id'] as String?;
          if (sellerId != null) {
            final found = await SupabaseService.client
                .from('stores')
                .select('name, address, lat, lng')
                .eq('owner_id', sellerId)
                .maybeSingle();
            if (found != null) store = Map<String, dynamic>.from(found);
          }
          final customerId = row['customer_id'] as String?;
          if (customerId != null) {
            final profile = await SupabaseService.client
                .from('profiles')
                .select('phone')
                .eq('id', customerId)
                .maybeSingle();
            phone = profile?['phone'] as String?;
          }
        } catch (e) {
          debugPrint('Run pickup/contact lookup failed: $e');
        }
      }
      if (!mounted) return;
      safeSetState(() {
        _order = row == null ? null : Map<String, dynamic>.from(row);
        _store = store;
        _customerPhone = phone;
        if (row == null) _loadFailed = true;
      });
    } catch (e) {
      debugPrint('Loading delivery run failed: $e');
      if (!silent) safeSetState(() => _loadFailed = true);
    }
    safeSetState(() => _isLoading = false);
  }

  String get _status =>
      (_order?['status'] as String? ?? '').trim().toLowerCase();

  bool get _isCod => (_order?['payment_method'] as String? ?? '') == 'cod';

  double get _total =>
      (_order?['total_amount'] as num?)?.toDouble() ?? 0;

  double get _fee => (_order?['delivery_fee'] as num?)?.toDouble() ?? 0;

  double get _tip => (_order?['tip'] as num?)?.toDouble() ?? 0;

  double get _cashToCollect =>
      _isCod && _status != 'delivered' && _status != 'cancelled' ? _total : 0;

  DateTime? get _createdAt =>
      DateTime.tryParse(_order?['created_at'] as String? ?? '');

  DateTime? get _deliveredAt =>
      DateTime.tryParse(_order?['delivered_at'] as String? ?? '');

  List<Map<String, dynamic>> get _items {
    final raw = _order?['order_items'] as List? ?? const [];
    return [
      for (final item in raw)
        if (item is Map) Map<String, dynamic>.from(item),
    ];
  }

  String get _shortId {
    final clean = widget.orderId.replaceAll('-', '');
    return clean.length <= 8 ? clean : clean.substring(0, 8);
  }

  Future<void> _pickUp() async {
    final userId = SupabaseService.client.auth.currentUser?.id;
    if (userId == null) return;
    setState(() => _busy = true);
    try {
      final rows = await SupabaseService.client
          .from('orders')
          .update({'status': 'out_for_delivery'})
          .eq('id', widget.orderId)
          .eq('delivery_id', userId)
          .eq('status', 'ready_for_pickup')
          .select('id');
      if (!mounted) return;
      if (rows.isEmpty) {
        roleSay(context, 'This order is no longer waiting for pickup.');
        await _load(silent: true);
        return;
      }
      await _load(silent: true);
      if (mounted) roleSay(context, 'Picked up. Head to the customer.');
    } catch (e) {
      debugPrint('Starting delivery failed: $e');
      if (mounted) roleSay(context, 'Could not start this delivery.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deliver() async {
    final order = _order;
    if (order == null) return;
    setState(() => _busy = true);
    try {
      final receipt = await DeliveryProofService.completeRun(
        context,
        order,
        customerPhone: _customerPhone,
      );
      if (receipt == null || !mounted) return;
      Navigator.pop(
        context,
        DeliveryRunResult(changed: true, receipt: receipt),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _navigate() {
    final order = _order;
    if (order == null) return;
    final l10n = AppLocalizations.of(context);
    final lat = (order['delivery_latitude'] as num?)?.toDouble();
    final lng = (order['delivery_longitude'] as num?)?.toDouble();
    if (lat == null || lng == null) {
      roleSay(context, l10n.deliveryOrdersNavigateFailed);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DeliveryNavigateScreen(
          destLat: lat,
          destLng: lng,
          title: l10n.deliveryOrdersNavigateToCustomer,
          address: order['delivery_address'] as String?,
        ),
      ),
    );
  }

  Future<void> _callCustomer() async {
    final phone = _customerPhone;
    if (phone == null || phone.trim().isEmpty) {
      roleSay(context, 'No phone number on this order.');
      return;
    }
    final ok = await LaunchActions.call(phone);
    if (!ok && mounted) {
      roleSay(context, AppLocalizations.of(context).deliveryOrdersCallFailed);
    }
  }

  void _openTimeline() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DeliveryTimelineScreen(orderId: widget.orderId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final order = _order;
    return Scaffold(
      backgroundColor: tokens.surface,
      appBar: GradientAppBar(
        centerTitle: true,
        title: const Text(
          'Delivery run',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Timeline',
            onPressed: _openTimeline,
            icon: const Icon(Iconsax.clock_copy, size: 22),
          ),
        ],
      ),
      body: RoleBody(
        loading: _isLoading,
        loadingMessage: l10n.deliveryOrdersLoading,
        failed: _loadFailed,
        errorTitle: l10n.deliveryOrdersLoadFailed,
        onRetry: () => _load(),
        child: order == null
            ? const SizedBox.shrink()
            : RefreshIndicator(
                onRefresh: () => _load(silent: true),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  children: [
                    _headerCard(tokens, l10n),
                    const SizedBox(height: 12),
                    _stopsCard(tokens, l10n, order),
                    const SizedBox(height: 12),
                    _contactRow(tokens, l10n),
                    const SizedBox(height: 12),
                    if (_items.isNotEmpty) _itemsCard(tokens),
                    if (_items.isNotEmpty) const SizedBox(height: 12),
                    _billCard(tokens),
                    if ((order['delivery_note'] as String? ?? '')
                        .trim()
                        .isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _noteCard(tokens, order['delivery_note'] as String),
                    ],
                    const SizedBox(height: 12),
                    _timelineCard(tokens),
                  ],
                ),
              ),
      ),
      bottomNavigationBar: order == null ? null : _bottomBar(tokens),
    );
  }

  Widget _card(AppTokens tokens, {required Widget child}) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: tokens.card,
      borderRadius: AppRadius.card,
      border: Border.all(color: tokens.border),
    ),
    child: child,
  );

  Widget _headerCard(AppTokens tokens, AppLocalizations l10n) {
    final stamp = DeliveryTimeline.stamp(_createdAt);
    return _card(
      tokens,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _statusChip(tokens, l10n)),
              Text(
                '#$_shortId',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: tokens.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _headline,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              height: 1.25,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Placed $stamp · ${DeliveryTimeline.day(_createdAt)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: tokens.textSecondary),
          ),
          if (_cashToCollect > 0) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: tokens.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Iconsax.money_3_copy,
                    size: 15,
                    color: tokens.primary,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Collect ${formatRupees(_cashToCollect)} cash',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: tokens.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  String get _headline {
    switch (_status) {
      case 'ready_for_pickup':
        return 'Order ready for pickup';
      case 'out_for_delivery':
        return 'Out for delivery';
      case 'delivered':
        return 'Order delivered';
      case 'cancelled':
        return 'Order cancelled';
      default:
        return 'The store is still packing this order';
    }
  }

  Widget _statusChip(AppTokens tokens, AppLocalizations l10n) {
    final (label, color) = switch (_status) {
      'ready_for_pickup' => (
        l10n.deliveryOrdersReadyForPickup,
        tokens.primary,
      ),
      'out_for_delivery' => (l10n.deliveryDashOutForDelivery, tokens.accent),
      'delivered' => (l10n.deliveryDashDeliveredLegend, tokens.success),
      'cancelled' => ('Cancelled', tokens.danger),
      _ => ('Preparing', tokens.accent),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
          color: color,
        ),
      ),
    );
  }

  Widget _stopsCard(
    AppTokens tokens,
    AppLocalizations l10n,
    Map<String, dynamic> order,
  ) {
    final storeName = (_store?['name'] as String?)?.trim();
    return _card(
      tokens,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RunStops(
            pickLabel: l10n.deliveryOrdersPickFrom,
            pickTitle: (storeName != null && storeName.isNotEmpty)
                ? storeName
                : l10n.deliveryOrdersStoreFallback,
            pickAddress: _store?['address'] as String?,
            dropLabel: l10n.deliveryOrdersDeliverTo,
            dropAddress:
                order['delivery_address'] as String? ?? l10n.deliveryNoAddress,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Pressable(
                  child: OutlinedButton.icon(
                    onPressed: _navigate,
                    icon: const Icon(Iconsax.routing_copy, size: 18),
                    label: Text(
                      l10n.deliveryOrdersNavigate,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Pressable(
                  child: OutlinedButton.icon(
                    onPressed: _openTimeline,
                    icon: const Icon(Iconsax.clock_copy, size: 18),
                    label: const Text(
                      'Timeline',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _contactRow(AppTokens tokens, AppLocalizations l10n) {
    final phone = _customerPhone?.trim() ?? '';
    return Row(
      children: [
        Expanded(
          child: Pressable(
            child: OutlinedButton.icon(
              onPressed: phone.isEmpty ? null : _callCustomer,
              icon: const Icon(Iconsax.call_copy, size: 18),
              label: Text(
                phone.isEmpty ? 'No customer number' : l10n.deliveryOrdersCall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _itemsCard(AppTokens tokens) {
    return _card(
      tokens,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Items to hand over',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          for (final item in _items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: tokens.surfaceAlt,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      '${(item['quantity'] as num?)?.toInt() ?? 1}×',
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _itemName(item),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.3,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatRupees(_itemLine(item)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: tokens.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _itemName(Map<String, dynamic> item) {
    final name = (item['product_name'] as String?)?.trim();
    final variant = (item['variant_name'] as String?)?.trim();
    final base = (name == null || name.isEmpty) ? 'Item' : name;
    return (variant == null || variant.isEmpty) ? base : '$base · $variant';
  }

  double _itemLine(Map<String, dynamic> item) {
    final price = (item['price'] as num?)?.toDouble() ?? 0;
    final qty = (item['quantity'] as num?)?.toInt() ?? 1;
    return price * qty;
  }

  Widget _billCard(AppTokens tokens) {
    return _card(
      tokens,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Bill and cash',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          _billLine(tokens, 'Order total', formatRupees(_total)),
          _billLine(tokens, 'Your delivery fee', formatRupees(_fee)),
          if (_tip > 0) _billLine(tokens, 'Customer tip', formatRupees(_tip)),
          Divider(color: tokens.border, height: 20),
          _billLine(
            tokens,
            _cashToCollect > 0 ? 'Cash to collect' : 'You earn on this run',
            formatRupees(_cashToCollect > 0 ? _cashToCollect : _fee + _tip),
            strong: true,
            color: _cashToCollect > 0 ? tokens.primary : tokens.success,
          ),
        ],
      ),
    );
  }

  Widget _billLine(
    AppTokens tokens,
    String label,
    String value, {
    bool strong = false,
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: strong ? 14 : 13,
                fontWeight: strong ? FontWeight.w600 : FontWeight.w500,
                color: tokens.textPrimary,
              ),
            ),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: strong ? 15 : 13,
              fontWeight: FontWeight.w600,
              color: color ?? tokens.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _noteCard(AppTokens tokens, String note) {
    return _card(
      tokens,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Iconsax.document_text_copy, size: 18, color: tokens.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Customer note',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: tokens.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  note,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: tokens.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _timelineCard(AppTokens tokens) {
    final steps = DeliveryTimeline.build(
      status: _status,
      createdAt: _createdAt,
      deliveredAt: _deliveredAt,
    );
    return _card(
      tokens,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Run timeline',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              Pressable(
                child: TextButton(
                  onPressed: _openTimeline,
                  child: const Text(
                    'View all',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
          for (final step in steps.take(3))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Icon(
                    step.done ? Iconsax.tick_circle_copy : Iconsax.clock_copy,
                    size: 16,
                    color: step.done ? tokens.success : tokens.border,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      step.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: step.current
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: step.done
                            ? tokens.textPrimary
                            : tokens.textSecondary,
                      ),
                    ),
                  ),
                  Text(
                    DeliveryTimeline.stamp(step.at),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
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

  Widget _bottomBar(AppTokens tokens) {
    final Widget child;
    switch (_status) {
      case 'ready_for_pickup':
        child = SlideToConfirm(
          label: 'Slide to mark picked up',
          busyLabel: 'Marking picked up…',
          icon: Iconsax.shopping_bag_copy,
          enabled: !_busy,
          onConfirm: _pickUp,
        );
        break;
      case 'out_for_delivery':
        child = SlideToConfirm(
          label: 'Slide to verify delivery',
          busyLabel: 'Checking the code…',
          icon: Iconsax.shield_tick_copy,
          color: tokens.success,
          enabled: !_busy,
          onConfirm: _deliver,
        );
        break;
      case 'delivered':
        child = _doneBanner(
          tokens,
          icon: Iconsax.tick_circle_copy,
          color: tokens.success,
          title: 'Delivered',
          body: 'This run is closed and your earnings are in.',
        );
        break;
      case 'cancelled':
        child = _doneBanner(
          tokens,
          icon: Iconsax.close_circle_copy,
          color: tokens.danger,
          title: 'Cancelled',
          body: 'The customer cancelled this order.',
        );
        break;
      default:
        child = _doneBanner(
          tokens,
          icon: Iconsax.box_copy,
          color: tokens.accent,
          title: 'Waiting for the store',
          body: 'You can head to the store once it is packed.',
        );
        break;
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: tokens.card,
        border: Border(top: BorderSide(color: tokens.border)),
      ),
      child: SafeArea(top: false, child: child),
    );
  }

  Widget _doneBanner(
    AppTokens tokens, {
    required IconData icon,
    required Color color,
    required String title,
    required String body,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 22, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
                Text(
                  body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.3,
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
