// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for orders screen.

import 'package:material_ui/material_ui.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../models/order.dart';
import '../providers/order_provider.dart';
import '../utils/constants.dart';
import '../utils/tokens.dart';
import '../widgets/gradient_app_bar.dart';
import '../widgets/app_network_image.dart';
import '../widgets/live_entrance.dart';
import '../widgets/role_common.dart';
import '../utils/format.dart';
import 'main_shell.dart';
import 'order_detail_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final Set<String> _seenIds = {};
  int _tab = 0;

  static bool _completed(Order o) {
    final s = o.status.toLowerCase();
    return s == 'delivered' || s == 'cancelled';
  }

  Widget _segment() {
    Widget tab(String label, int index) {
      final active = _tab == index;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _tab = index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? AppConstants.primaryColor : const Color(0xFFE9EDF2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: active ? Colors.white : AppConstants.textSecondaryColor,
              ),
            ),
          ),
        ),
      );
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          tab('Ongoing', 0),
          const SizedBox(width: 6),
          tab('Completed', 1),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final orderProvider = context.watch<OrderProvider>();
    final allOrders = orderProvider.orders;
    final orders = allOrders
        .where((o) => _tab == 0 ? !_completed(o) : _completed(o))
        .toList();

    if (orderProvider.loadFailed && orders.isEmpty) {
      return Scaffold(
        backgroundColor: AppConstants.backgroundColor,
        appBar: GradientAppBar(
          title: Text(
            l10n.ordersTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          centerTitle: true,
        ),
        body: RoleError(
          title: l10n.ordersLoadFailed,
          onRetry: orderProvider.loadOrders,
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      appBar: GradientAppBar(
        title: Text(
          l10n.ordersTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        onRefresh: orderProvider.loadOrders,
        child: Column(
          children: [
            _segment(),
            Expanded(
              child: orders.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.45,
                          child: RoleEmpty(
                            icon: Iconsax.receipt_copy,
                            title: _tab == 0
                                ? l10n.ordersEmptyTitle
                                : 'No completed orders yet',
                            message: _tab == 0
                                ? l10n.ordersEmptyBody
                                : 'Your delivered and cancelled orders will appear here.',
                            action: _tab == 0
                                ? SizedBox(
                                    height: AppControl.lg,
                                    child: ElevatedButton.icon(
                                      onPressed: () => MainShell.goTo(
                                        context,
                                        MainShell.home,
                                      ),
                                      icon: const Icon(
                                        Iconsax.shopping_bag_copy,
                                        size: 18,
                                      ),
                                      label: const Text(
                                        'Start shopping',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        16,
                        8,
                        16,
                        16 + MediaQuery.of(context).padding.bottom,
                      ),
                      itemCount: orders.length,
                      itemBuilder: (context, index) => LiveEntrance(
                        key: ValueKey(orders[index].id),
                        id: orders[index].id,
                        seen: _seenIds,
                        child: GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => OrderDetailScreen(orderId: orders[index].id),
                              ),
                            );
                          },
                          child: _OrderCard(order: orders[index]),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final Order order;

  const _OrderCard({required this.order});

  static Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'delivered':
        return AppConstants.successColor;
      case 'cancelled':
        return AppConstants.dangerColor;
      default:
        return const Color(0xFFF59E0B);
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor(order.status);
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.listGap),
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.card,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 46,
                  height: 46,
                  color: AppConstants.backgroundColor,
                  child:
                      (order.items.isNotEmpty &&
                          order.items.first.product.gallery.isNotEmpty)
                      ? AppNetworkImage(
                          order.items.first.product.gallery.first,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(
                            Iconsax.receipt_copy,
                            size: 20,
                            color: Colors.grey,
                          ),
                        )
                      : const Icon(
                          Iconsax.receipt_copy,
                          size: 20,
                          color: Colors.grey,
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _itemsSummary(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${order.formattedDate} · ${order.shortRef}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF757575),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(scale: animation, child: child),
                ),
                child: Container(
                  key: ValueKey(order.status),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    order.statusLabel,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppLocalizations.of(context).ordersTotal,
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: 12.5,
                  color: Color(0xFF757575),
                ),
              ),
              Text(
                formatRupees(order.totalAmount),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 15.5,
                  color: AppConstants.primaryColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _itemsSummary() {
    if (order.items.isEmpty) return '';
    final first = order.items.first;
    final summary = '${first.product.name} × ${first.quantity}';
    final more = order.items.length - 1;
    return more > 0 ? '$summary +$more more' : summary;
  }
}
