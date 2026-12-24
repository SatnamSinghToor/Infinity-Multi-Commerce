// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for admin orders screen.

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../../services/firebase_service.dart';
import '../../utils/constants.dart';
import '../../utils/safe_state.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/role_common.dart';

class AdminOrdersScreen extends StatefulWidget {
  const AdminOrdersScreen({super.key});

  @override
  State<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends State<AdminOrdersScreen> {
  static const _statuses = [
    'All',
    'pending',
    'accepted',
    'preparing',
    'out_for_delivery',
    'delivered',
    'cancelled',
  ];

  bool _loading = true;
  bool _loadFailed = false;
  String _selectedStatus = 'All';
  List<Map<String, dynamic>> _orders = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    safeSetState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      var query = FirebaseService.client
          .from('orders')
          .select('id, status, total_amount, payment_method, created_at');
      if (_selectedStatus != 'All') {
        query = query.eq('status', _selectedStatus);
      }
      final rows = await query.order('created_at', ascending: false).limit(60);
      safeSetState(() => _orders = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      debugPrint('admin orders load failed: $e');
      safeSetState(() => _loadFailed = true);
    } finally {
      safeSetState(() => _loading = false);
    }
  }

  Future<void> _updateStatus(String id, String newStatus) async {
    try {
      await FirebaseService.client
          .from('orders')
          .update({'status': newStatus})
          .eq('id', id);
      await _load();
    } catch (e) {
      debugPrint('admin order status update failed: $e');
      if (!mounted) return;
      roleSay(context, "Couldn't update the order status. Try again.");
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'delivered':
        return const Color(0xFF16A34A);
      case 'cancelled':
        return const Color(0xFFDC2626);
      case 'out_for_delivery':
        return const Color(0xFF0891B2);
      case 'preparing':
        return const Color(0xFF7C3AED);
      case 'accepted':
        return const Color(0xFF2563EB);
      default:
        return const Color(0xFFD97706);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      appBar: GradientAppBar(
        title: const Text(
          'Order Management',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              itemCount: _statuses.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final st = _statuses[i];
                final selected = st == _selectedStatus;
                return ChoiceChip(
                  label: Text(st, maxLines: 1, overflow: TextOverflow.ellipsis),
                  selected: selected,
                  onSelected: (_) {
                    safeSetState(() => _selectedStatus = st);
                    _load();
                  },
                );
              },
            ),
          ),
          Expanded(
            child: RoleBody(
              loading: _loading,
              loadingMessage: 'Loading orders…',
              failed: _loadFailed,
              errorTitle: "Couldn't load orders",
              onRetry: _load,
              child: _orders.isEmpty
                  ? Center(
                      child: Text(
                        'No orders found.',
                        style: GoogleFonts.poppins(
                          color: AppConstants.textSecondaryColor,
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _orders.length,
                        itemBuilder: (_, i) {
                          final o = _orders[i];
                          final id = o['id'].toString();
                          final status = (o['status'] as String?) ?? 'pending';
                          final total =
                              (o['total_amount'] as num?)?.toInt() ?? 0;
                          final color = _statusColor(status);
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(color: Colors.grey.shade200),
                            ),
                            child: ListTile(
                              onTap: () => _openOrderReplay(context, o),
                              leading: CircleAvatar(
                                backgroundColor: color.withValues(alpha: 0.12),
                                child: Icon(Iconsax.receipt_item_copy, color: color),
                              ),
                              title: Text(
                                'Order #${id.length > 8 ? id.substring(0, 8) : id}',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                '₹$total • ${(o['payment_method'] as String?) ?? 'COD'}',
                                style: GoogleFonts.poppins(fontSize: 12),
                              ),
                              trailing: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  status,
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: color,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  void _openOrderReplay(BuildContext context, Map<String, dynamic> o) {
    final id = o['id'].toString();
    final status = (o['status'] as String?) ?? 'pending';
    final total = (o['total_amount'] as num?)?.toInt() ?? 0;
    final commission = (total * 0.15).round();
    const deliveryCost = 25;
    final netProfit = commission - deliveryCost;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Order Replay & P&L',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'ID: $id\nStatus: $status • Total: ₹$total',
              style: GoogleFonts.poppins(fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Commission: ₹$commission',
                    style: GoogleFonts.poppins(fontSize: 12),
                  ),
                  Text(
                    'Delivery: ₹$deliveryCost',
                    style: GoogleFonts.poppins(fontSize: 12),
                  ),
                  Text(
                    'Net: ₹$netProfit',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: netProfit >= 0
                          ? const Color(0xFF16A34A)
                          : const Color(0xFFDC2626),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final next in const [
                  'accepted',
                  'preparing',
                  'out_for_delivery',
                  'delivered',
                  'cancelled',
                ])
                  OutlinedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _updateStatus(id, next);
                    },
                    child: Text(
                      next,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
