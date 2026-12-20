// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T09:00:00Z | Description: Every status of one delivery run, with the time each step was reached.

import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/order_status_event.dart';
import '../../services/supabase_service.dart';
import '../../utils/delivery_timeline.dart';
import '../../utils/safe_state.dart';
import '../../utils/tokens.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/role_common.dart';

class DeliveryTimelineScreen extends StatefulWidget {
  final String orderId;

  const DeliveryTimelineScreen({super.key, required this.orderId});

  @override
  State<DeliveryTimelineScreen> createState() => _DeliveryTimelineScreenState();
}

class _DeliveryTimelineScreenState extends State<DeliveryTimelineScreen> {
  bool _isLoading = true;
  bool _loadFailed = false;
  bool _eventsMissing = false;

  String _status = '';
  DateTime? _createdAt;
  DateTime? _deliveredAt;
  Map<String, DateTime> _events = const {};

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
      final row = await SupabaseService.client
          .from('orders')
          .select('status, created_at, delivered_at')
          .eq('id', widget.orderId)
          .maybeSingle();
      if (row == null) {
        safeSetState(() {
          _loadFailed = true;
          _isLoading = false;
        });
        return;
      }

      var events = <OrderStatusEvent>[];
      var missing = false;
      try {
        final rows = await SupabaseService.client
            .from('order_status_events')
            .select('status, created_at, actor_id')
            .eq('order_id', widget.orderId)
            .order('created_at');
        events = [
          for (final event in List<Map<String, dynamic>>.from(rows))
            OrderStatusEvent.fromRow(event),
        ];
      } catch (e) {
        // The table arrives with its own migration; older databases still get
        // the stamps orders already carry.
        debugPrint('Timeline events unavailable: $e');
        missing = true;
      }

      safeSetState(() {
        _status = (row['status'] as String? ?? '').trim().toLowerCase();
        _createdAt = DateTime.tryParse(row['created_at'] as String? ?? '');
        _deliveredAt = DateTime.tryParse(row['delivered_at'] as String? ?? '');
        _events = OrderStatusEvent.timesByStatus(events);
        _eventsMissing = missing;
      });
    } catch (e) {
      debugPrint('Loading the run timeline failed: $e');
      safeSetState(() => _loadFailed = true);
    }
    safeSetState(() => _isLoading = false);
  }

  IconData _icon(String status) {
    switch (status) {
      case 'confirmed':
        return Iconsax.tick_circle_copy;
      case 'preparing':
        return Iconsax.box_copy;
      case 'ready_for_pickup':
        return Iconsax.shop_copy;
      case 'out_for_delivery':
        return Iconsax.truck_fast_copy;
      case 'delivered':
        return Iconsax.verify_copy;
      case 'cancelled':
        return Iconsax.close_circle_copy;
      default:
        return Iconsax.clock_copy;
    }
  }

  String get _shortId {
    final clean = widget.orderId.replaceAll('-', '');
    return clean.length <= 8 ? clean : clean.substring(0, 8);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final steps = DeliveryTimeline.build(
      status: _status,
      createdAt: _createdAt,
      deliveredAt: _deliveredAt,
      events: _events,
    );
    return Scaffold(
      backgroundColor: tokens.surface,
      appBar: GradientAppBar(
        centerTitle: true,
        title: const Text(
          'Order timeline',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: const Icon(Iconsax.refresh_copy, size: 21),
          ),
        ],
      ),
      body: RoleBody(
        loading: _isLoading,
        loadingMessage: l10n.deliveryOrdersLoading,
        failed: _loadFailed,
        errorTitle: l10n.deliveryOrdersLoadFailed,
        onRetry: _load,
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              _summary(tokens),
              const SizedBox(height: 13),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
                decoration: BoxDecoration(
                  color: tokens.card,
                  borderRadius: AppRadius.card,
                  border: Border.all(color: tokens.border),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < steps.length; i++)
                      _stepRow(
                        tokens,
                        steps[i],
                        last: i == steps.length - 1,
                      ),
                  ],
                ),
              ),
              if (_eventsMissing) ...[
                const SizedBox(height: 12),
                Text(
                  'This order was placed before step times were recorded, so '
                  'only the timestamps we already had are shown.',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.35,
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _summary(AppTokens tokens) {
    final complete = _status == 'delivered';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.card,
        borderRadius: AppRadius.card,
        border: Border.all(color: tokens.border),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: (complete ? tokens.success : tokens.primary).withValues(
                alpha: 0.12,
              ),
              shape: BoxShape.circle,
            ),
            child: Icon(
              complete ? Iconsax.verify_copy : Iconsax.truck_fast_copy,
              size: 21,
              color: complete ? tokens.success : tokens.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  complete ? 'Complete timeline' : 'Live run timeline',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
                Text(
                  'Order #$_shortId · ${DeliveryTimeline.day(_createdAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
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

  Widget _stepRow(AppTokens tokens, DeliveryTimelineStep step, {
    required bool last,
  }) {
    final color = step.pending
        ? tokens.border
        : step.cancelled
        ? tokens.danger
        : step.done
        ? tokens.success
        : tokens.primary;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 34,
            child: Column(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: step.current ? color : Colors.transparent,
                      width: 1.4,
                    ),
                  ),
                  child: Icon(
                    _icon(step.status),
                    size: 15,
                    color: step.pending ? tokens.textSecondary : color,
                  ),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: step.done ? color.withValues(alpha: 0.35) : tokens.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 10 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          step.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: step.current
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: step.pending
                                ? tokens.textSecondary
                                : tokens.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        DeliveryTimeline.stamp(step.at),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: step.current
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: step.current ? color : tokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    step.hint,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.3,
                      color: tokens.textSecondary,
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
