// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for my boost requests screen.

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
import '../../widgets/role_common.dart';

class MyBoostRequestsScreen extends StatefulWidget {
  const MyBoostRequestsScreen({super.key});

  @override
  State<MyBoostRequestsScreen> createState() => _MyBoostRequestsScreenState();
}

class _MyBoostRequestsScreenState extends State<MyBoostRequestsScreen> {
  bool _isLoading = true;
  bool _loadFailed = false;
  List<Map<String, dynamic>> _slots = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = context.read<AuthProvider>().userId;
    safeSetState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    try {
      final rows = await SupabaseService.client
          .from('sponsored_slots')
          .select('*, products(name)')
          .eq('seller_id', uid)
          .order('created_at', ascending: false);
      safeSetState(() => _slots = List<Map<String, dynamic>>.from(rows));
    } catch (_) {
      safeSetState(() => _loadFailed = true);
    }
    safeSetState(() => _isLoading = false);
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'APPROVED':
        return AppConstants.successColor;
      case 'REJECTED':
        return AppConstants.dangerColor;
      default:
        return Colors.orange;
    }
  }

  String _statusLabel(String status) {
    if (status.isEmpty) return status;
    return status[0] + status.substring(1).toLowerCase().replaceAll('_', ' ');
  }

  Widget _buildSlotCard(Map<String, dynamic> slot, AppLocalizations l10n) {
    final status = slot['status'] as String? ?? 'PENDING';
    final productName =
        (slot['products'] as Map?)?['name'] as String? ??
        l10n.sellerBoostsProductFallback;
    final color = _statusColor(status);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  slot['headline'] as String? ?? '',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  _statusLabel(status),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.sellerBoostsProduct(productName),
            style: const TextStyle(
              fontSize: 13,
              color: AppConstants.textSecondaryColor,
            ),
          ),
          Text(
            l10n.sellerBoostsDaysFee(
              (slot['duration_days'] as num?)?.toInt() ?? 0,
              formatRupees((slot['fee_amount'] as num?) ?? 0),
            ),
            style: const TextStyle(
              fontSize: 12,
              color: AppConstants.textSecondaryColor,
            ),
          ),
          if (status == 'REJECTED' && slot['rejection_reason'] != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                l10n.sellerBoostsReason(slot['rejection_reason'] as String),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppConstants.textSecondaryColor,
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      body: Column(
        children: [
          RolePageHeader(title: l10n.sellerBoostsTitle),
          Expanded(
            child: RoleBody(
              loading: _isLoading,
              loadingMessage: l10n.sellerBoostsLoading,
              failed: _loadFailed,
              errorTitle: l10n.sellerBoostsLoadFailed,
              onRetry: _load,
              child: _slots.isEmpty
                  ? RoleEmpty(
                      icon: Iconsax.tag_copy,
                      title: l10n.sellerBoostsEmptyTitle,
                      message: l10n.sellerBoostsEmptyBody,
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _slots.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.listGap),
                        itemBuilder: (context, index) =>
                            _buildSlotCard(_slots[index], l10n),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
