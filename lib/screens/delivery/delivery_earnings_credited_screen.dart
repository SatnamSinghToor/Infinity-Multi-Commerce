// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T09:00:00Z | Description: The screen a rider sees once a run is closed and the fee is credited.

import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/delivery_run_receipt.dart';
import '../../utils/constants.dart';
import '../../utils/delivery_timeline.dart';
import '../../utils/format.dart';
import '../../utils/tokens.dart';
import '../../widgets/pressable.dart';
import 'delivery_earnings_screen.dart';

class DeliveryEarningsCreditedScreen extends StatelessWidget {
  final DeliveryRunReceipt receipt;

  const DeliveryEarningsCreditedScreen({super.key, required this.receipt});

  void _openEarnings(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const DeliveryEarningsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Scaffold(
      backgroundColor: tokens.surface,
      appBar: AppBar(
        backgroundColor: tokens.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Iconsax.close_circle_copy, size: 22),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.6, end: 1),
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutBack,
              builder: (context, value, child) =>
                  Transform.scale(scale: value, child: child),
              child: Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  color: tokens.success.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Iconsax.tick_circle_copy,
                  size: 46,
                  color: tokens.success,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Delivery complete',
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            receipt.feeRecorded
                ? 'Your earning is credited to this week’s payouts.'
                : AppLocalizations.of(context).deliveryOrdersFeeNotRecorded,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: Text(
              formatRupees(receipt.credited),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w700,
                color: tokens.success,
              ),
            ),
          ),
          Center(
            child: Text(
              'credited on this run',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
                color: tokens.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: tokens.card,
              borderRadius: AppRadius.card,
              border: Border.all(color: tokens.border),
            ),
            child: Column(
              children: [
                _line(tokens, 'Delivery fee', formatRupees(receipt.fee)),
                if (receipt.tip > 0)
                  _line(tokens, 'Customer tip', formatRupees(receipt.tip)),
                if (receipt.hasCash)
                  _line(
                    tokens,
                    'Cash collected from customer',
                    formatRupees(receipt.cashToCollect),
                    color: tokens.primary,
                  ),
                Divider(color: tokens.border, height: 20),
                _line(
                  tokens,
                  'Order',
                  '#${receipt.shortId}',
                  muted: true,
                ),
                _line(
                  tokens,
                  'Closed at',
                  DeliveryTimeline.stamp(receipt.at),
                  muted: true,
                ),
                if (receipt.address.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Iconsax.location_copy,
                          size: 15,
                          color: tokens.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            receipt.address,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.3,
                              color: tokens.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: AppControl.lg,
            child: Pressable(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: tokens.primary,
                  side: BorderSide(color: tokens.primary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => _openEarnings(context),
                icon: const Icon(Iconsax.wallet_3_copy, size: 18),
                label: const Text(
                  'View earnings',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: AppControl.lg,
            child: Pressable(
              child: ElevatedButton(
                onPressed: () => Navigator.maybePop(context),
                child: const Text(
                  'Back to deliveries',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(
    AppTokens tokens,
    String label,
    String value, {
    Color? color,
    bool muted = false,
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
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: tokens.textPrimary,
              ),
            ),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: muted ? FontWeight.w500 : FontWeight.w600,
              color: color ?? (muted ? tokens.textSecondary : tokens.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
