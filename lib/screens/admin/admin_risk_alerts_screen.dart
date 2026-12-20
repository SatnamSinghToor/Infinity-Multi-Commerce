// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for admin risk alerts screen.

import 'package:material_ui/material_ui.dart';

import '../../services/supabase_service.dart';
import '../../utils/tokens.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/role_common.dart';

class AdminRiskAlertsScreen extends StatefulWidget {
  const AdminRiskAlertsScreen({super.key});
  @override
  State<AdminRiskAlertsScreen> createState() => _AdminRiskAlertsScreenState();
}

class _AdminRiskAlertsScreenState extends State<AdminRiskAlertsScreen> {
  bool _loading = true;
  bool _loadFailed = false;
  List<Map<String, dynamic>> _alerts = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await SupabaseService.client
          .from('risk_alerts')
          .select()
          .order('created_at', ascending: false)
          .limit(250);
      if (mounted) {
        setState(() {
          _alerts = List<Map<String, dynamic>>.from(rows);
          _loading = false;
          _loadFailed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadFailed = true;
        });
      }
    }
  }

  Future<void> _review(Map<String, dynamic> row, String status) async {
    try {
      await SupabaseService.client
          .from('risk_alerts')
          .update({
            'status': status,
            'reviewed_by': SupabaseService.client.auth.currentUser?.id,
            'reviewed_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', row['id']);
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not update review.',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.tokens.surface,
    appBar: GradientAppBar(
      title: const Text(
        'Risk review',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      centerTitle: true,
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _loadFailed
        ? RoleError(
            title: "Couldn't load the risk alerts",
            onRetry: () {
              setState(() => _loading = true);
              _load();
            },
          )
        : RefreshIndicator(
            onRefresh: _load,
            child: _alerts.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 180),
                      Center(child: Text('No risk alerts.')),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _alerts.length,
                    itemBuilder: (context, index) {
                      final row = _alerts[index];
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      (row['signal'] as String? ?? '')
                                          .replaceAll('_', ' ')
                                          .toUpperCase(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Text('Score ${row['score']}'),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(row['details'] as String? ?? ''),
                              Text(
                                'Customer ${row['subject_user_id']} · ${row['order_id'] ?? 'No linked order'}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: context.tokens.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Chip(
                                    label: Text(
                                      row['status'] as String? ?? 'new',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const Spacer(),
                                  if (row['status'] == 'new') ...[
                                    TextButton(
                                      onPressed: () => _review(row, 'cleared'),
                                      child: const Text(
                                        'Clear',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    FilledButton(
                                      onPressed: () => _review(row, 'reviewed'),
                                      child: const Text(
                                        'Mark reviewed',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
  );
}
