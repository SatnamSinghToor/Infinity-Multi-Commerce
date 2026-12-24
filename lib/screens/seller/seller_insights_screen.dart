// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for seller insights screen.

import 'package:material_ui/material_ui.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../services/firebase_service.dart';
import '../../utils/constants.dart';
import '../../utils/format.dart';
import '../../widgets/role_common.dart';

class SellerInsightsScreen extends StatefulWidget {
  const SellerInsightsScreen({super.key});

  @override
  State<SellerInsightsScreen> createState() => _SellerInsightsScreenState();
}

class _SellerInsightsScreenState extends State<SellerInsightsScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _growth = [];
  List<Map<String, dynamic>> _forecast = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final sellerId = context.read<AuthProvider>().userId;
    try {
      final client = FirebaseService.client;
      final results = await Future.wait([
        client.rpc('seller_growth_analytics', params: {'p_days': 30}),
        client
            .from('products')
            .select('id, name, stock, expiry_date')
            .eq('seller_id', sellerId),
        client
            .from('orders')
            .select('created_at, order_items(product_id, quantity)')
            .eq('seller_id', sellerId)
            .neq('status', 'cancelled')
            .gte(
              'created_at',
              DateTime.now()
                  .subtract(const Duration(days: 56))
                  .toUtc()
                  .toIso8601String(),
            ),
      ]);
      final growth = List<Map<String, dynamic>>.from(results[0] as List);
      final products = List<Map<String, dynamic>>.from(results[1] as List);
      final orders = List<Map<String, dynamic>>.from(results[2] as List);
      final unitsByProduct = <String, List<int>>{};
      for (final product in products) {
        unitsByProduct[product['id'] as String] = List.filled(7, 0);
      }
      for (final order in orders) {
        final created = DateTime.tryParse(order['created_at'] as String? ?? '')
            ?.toLocal();
        if (created == null) continue;
        final weekday = created.weekday - 1;
        for (final item in (order['order_items'] as List? ?? const [])) {
          final row = Map<String, dynamic>.from(item as Map);
          final bucket = unitsByProduct[row['product_id'] as String?];
          if (bucket != null) {
            bucket[weekday] += (row['quantity'] as num?)?.toInt() ?? 0;
          }
        }
      }
      final forecast =
          products.map((product) {
            final units = unitsByProduct[product['id']]!;

            final estimate = (units[DateTime.now().weekday - 1] / 8).ceil();
            return {
              ...product,
              'daily_estimate': estimate,
              'seven_day_estimate': (units.reduce((a, b) => a + b) / 8).ceil(),
            };
          }).toList()..sort(
            (a, b) =>
                ((b['seven_day_estimate'] as int) - (b['stock'] as num).toInt())
                    .compareTo(
                      (a['seven_day_estimate'] as int) -
                          (a['stock'] as num).toInt(),
                    ),
          );
      if (!mounted) return;
      setState(() {
        _growth = growth;
        _forecast = forecast;
        _loading = false;
      });
    } catch (e) {
      debugPrint('Seller insights failed to load: $e');
      if (!mounted) return;
      setState(() {
        _error = 'Could not load seller insights. Please try again.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppConstants.backgroundColor,
    body: Column(
      children: [
        RolePageHeader(title: 'Growth & demand'),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? RoleError(
                  title: "Couldn't load your insights",
                  onRetry: () {
                    setState(() {
                      _loading = true;
                      _error = null;
                    });
                    _load();
                  },
                )
              : RefreshIndicator(
                  onRefresh: () async {
                    setState(() => _loading = true);
                    await _load();
                  },
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const Text(
                        'Product funnel · last 30 days',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Views, cart interest and paid order performance.',
                      ),
                      const SizedBox(height: 12),
                      ..._growth.map((p) => _GrowthCard(product: p)),
                      const SizedBox(height: 20),
                      const Text(
                        'Inventory alerts',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ..._forecast
                          .where((p) {
                            final stock = (p['stock'] as num?)?.toInt() ?? 0;
                            final expiry = DateTime.tryParse(
                              p['expiry_date'] as String? ?? '',
                            );
                            return stock <= 5 ||
                                (expiry != null &&
                                    expiry.isBefore(
                                      DateTime.now().add(
                                        const Duration(days: 14),
                                      ),
                                    ));
                          })
                          .map((p) {
                            final stock = (p['stock'] as num?)?.toInt() ?? 0;
                            final expiry = DateTime.tryParse(
                              p['expiry_date'] as String? ?? '',
                            );
                            final reason = stock <= 0
                                ? 'Out of stock'
                                : stock <= 5
                                ? 'Low stock · $stock left'
                                : 'Expires ${expiry!.toLocal().toString().split(' ').first}';
                            return Card(
                              child: ListTile(
                                leading: Icon(
                                  stock <= 5
                                      ? Iconsax.box_2_copy
                                      : Iconsax.calendar_remove_copy,
                                  color: stock <= 5
                                      ? AppConstants.primaryColor
                                      : Colors.deepOrange,
                                ),
                                title: Text(p['name'] as String? ?? 'Product'),
                                subtitle: Text(reason),
                              ),
                            );
                          }),
                      if (!_forecast.any((p) {
                        final stock = (p['stock'] as num?)?.toInt() ?? 0;
                        final expiry = DateTime.tryParse(
                          p['expiry_date'] as String? ?? '',
                        );
                        return stock <= 5 ||
                            (expiry != null &&
                                expiry.isBefore(
                                  DateTime.now().add(const Duration(days: 14)),
                                ));
                      }))
                        const Card(
                          child: ListTile(
                            leading: Icon(
                              Iconsax.tick_circle_copy,
                              color: Colors.green,
                            ),
                            title: Text(
                              'No low-stock or near-expiry products.',
                            ),
                          ),
                        ),
                      const SizedBox(height: 20),
                      const Text(
                        'Restock outlook · next 7 days',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'A simple estimate from the last 8 weeks, compared with current stock.',
                      ),
                      const SizedBox(height: 12),
                      ..._forecast.map((p) {
                        final expected = p['seven_day_estimate'] as int;
                        final stock = (p['stock'] as num?)?.toInt() ?? 0;
                        final reorder = (expected - stock).clamp(0, 999999);
                        return Card(
                          child: ListTile(
                            title: Text(p['name'] as String? ?? 'Product'),
                            subtitle: Text(
                              'Est. ${p['daily_estimate']} today · $expected units this week · $stock in stock',
                            ),
                            trailing: reorder > 0
                                ? Text(
                                    'Restock $reorder',
                                    style: const TextStyle(
                                      color: AppConstants.primaryColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  )
                                : const Icon(
                                    Iconsax.tick_circle_copy,
                                    color: Colors.green,
                                  ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
        ),
      ],
    ),
  );
}

class _GrowthCard extends StatelessWidget {
  final Map<String, dynamic> product;
  const _GrowthCard({required this.product});
  @override
  Widget build(BuildContext context) {
    String n(String key) => '${(product[key] as num?)?.toInt() ?? 0}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              product['product_name'] as String? ?? 'Product',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 8,
              children: [
                _Metric('Views', n('views')),
                _Metric('Cart adds', n('cart_adds')),
                _Metric('Orders', n('order_count')),
                _Metric('Sold', n('units_sold')),
                _Metric(
                  'Conversion',
                  '${(product['conversion_percent'] as num?)?.toStringAsFixed(1) ?? '0'}%',
                ),
                _Metric(
                  'Revenue',
                  formatRupees((product['revenue'] as num?) ?? 0),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label, value;
  const _Metric(this.label, this.value);
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
