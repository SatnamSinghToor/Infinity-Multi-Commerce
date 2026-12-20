// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for admin reliability screen.

import 'package:material_ui/material_ui.dart';

import '../../services/supabase_service.dart';
import '../../utils/constants.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/role_common.dart';

class AdminReliabilityScreen extends StatefulWidget {
  const AdminReliabilityScreen({super.key});
  @override
  State<AdminReliabilityScreen> createState() => _AdminReliabilityScreenState();
}

class _AdminReliabilityScreenState extends State<AdminReliabilityScreen> {
  bool _loading = true;
  Map<String, dynamic> _metrics = {};
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await SupabaseService.client.rpc(
        'admin_reliability_metrics',
      );
      if (mounted) {
        setState(() {
          _metrics = Map<String, dynamic>.from(data as Map);
          _loading = false;
          _error = null;
        });
      }
    } catch (e) {
      debugPrint('Platform reliability failed to load: $e');
      if (mounted) {
        setState(() {
          _error = 'Could not load platform reliability.';
          _loading = false;
        });
      }
    }
  }

  String _value(String key, {bool percent = false}) {
    final v = _metrics[key] as num?;
    if (v == null) return '0';
    return percent ? '${v.toStringAsFixed(1)}%' : v.round().toString();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppConstants.backgroundColor,
    appBar: GradientAppBar(
      title: const Text(
        'Marketplace reliability',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      centerTitle: true,
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? RoleError(
            title: "Couldn't load platform reliability",
            onRetry: () {
              setState(() {
                _loading = true;
                _error = null;
              });
              _load();
            },
          )
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Last 30 days',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 1.5,
                  children: [
                    _MetricCard('Orders', _value('orders_30d')),
                    _MetricCard(
                      'Delivered',
                      _value('delivery_success_percent', percent: true),
                    ),
                    _MetricCard(
                      'Cancelled',
                      _value('cancel_percent', percent: true),
                    ),
                    _MetricCard(
                      'Median delivery',
                      '${_value('median_delivery_minutes')} min',
                    ),
                    _MetricCard('Late open orders', _value('late_open')),
                    _MetricCard('Open issues', _value('open_issues')),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Late open means an order has remained undelivered for over two hours. Delivery time is measured from order creation to delivery proof.',
                  style: TextStyle(color: AppConstants.textSecondaryColor),
                ),
              ],
            ),
          ),
  );
}

class _MetricCard extends StatelessWidget {
  final String title, value;
  const _MetricCard(this.title, this.value);
  @override
  Widget build(BuildContext context) => Card(
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: AppConstants.primaryColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(title),
        ],
      ),
    ),
  );
}
