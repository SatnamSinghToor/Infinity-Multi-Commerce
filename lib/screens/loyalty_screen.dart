// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for loyalty screen.

import 'package:material_ui/material_ui.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/firebase_service.dart';
import '../utils/constants.dart';
import '../widgets/gradient_app_bar.dart';

class LoyaltyScreen extends StatefulWidget {
  const LoyaltyScreen({super.key});
  @override
  State<LoyaltyScreen> createState() => _LoyaltyScreenState();
}

class _LoyaltyScreenState extends State<LoyaltyScreen> {
  bool _loading = true;
  int _points = 0;
  List<Map<String, dynamic>> _entries = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = context.read<AuthProvider>().userId;
    try {
      final results = await Future.wait([
        FirebaseService.client
            .from('loyalty_wallets')
            .select('points')
            .eq('user_id', uid)
            .maybeSingle(),
        FirebaseService.client
            .from('loyalty_ledger')
            .select('points, reason, created_at')
            .eq('user_id', uid)
            .order('created_at', ascending: false)
            .limit(50),
      ]);
      if (!mounted) return;
      setState(() {
        _points = ((results[0] as Map?)?['points'] as num?)?.toInt() ?? 0;
        _entries = List<Map<String, dynamic>>.from(results[1] as List);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _redeem() async {
    try {
      final credit = await FirebaseService.client.rpc(
        'redeem_loyalty_points',
        params: {'p_points': 100},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '100 points added ₹$credit to your wallet.',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not redeem points.',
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
    backgroundColor: AppConstants.backgroundColor,
    appBar: GradientAppBar(
      title: const Text(
        'Infinity Rewards',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      centerTitle: true,
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  color: const Color(0xFFFFF1E6),
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      children: [
                        const Icon(
                          Iconsax.medal_star_copy,
                          color: AppConstants.primaryColor,
                          size: 38,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$_points points',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Earn 1 point for every ₹100 in delivered orders.',
                        ),
                        const SizedBox(height: 12),
                        if (_points >= 100)
                          FilledButton.icon(
                            onPressed: _redeem,
                            icon: const Icon(Iconsax.wallet_3_copy),
                            label: const Text(
                              'Redeem 100 points · ₹10 wallet credit',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        if (_points < 100)
                          const Text(
                            'Collect 100 points to redeem ₹10 to your wallet.',
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Points history',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                if (_entries.isEmpty)
                  const Card(
                    child: ListTile(
                      title: Text(
                        'Points from delivered orders will appear here.',
                      ),
                    ),
                  ),
                for (final entry in _entries)
                  Card(
                    child: ListTile(
                      leading: const Icon(
                        Iconsax.tick_circle_copy,
                        color: AppConstants.successColor,
                      ),
                      title: Text(entry['reason'] as String? ?? 'Order reward'),
                      subtitle: Text(
                        DateTime.tryParse(entry['created_at'] as String? ?? '')
                                ?.toLocal()
                                .toString()
                                .split('.')
                                .first ??
                            '',
                      ),
                      trailing: Text(
                        '+${entry['points']}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppConstants.successColor,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
  );
}
