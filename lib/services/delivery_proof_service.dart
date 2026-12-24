// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T09:00:00Z | Description: Closes a rider run through the OTP screen and records what was earned.

import 'package:material_ui/material_ui.dart';
import 'package:supabase/supabase.dart' show PostgrestException;

import '../models/delivery_run_receipt.dart';
import '../screens/delivery/delivery_otp_screen.dart';
import 'supabase_service.dart';

class DeliveryProofService {
  const DeliveryProofService._();

  /// Opens the code-and-photo screen. When the customer's code is verified the
  /// fee is written to `delivery_earnings`, and the receipt comes back so the
  /// caller can show what was credited.
  static Future<DeliveryRunReceipt?> completeRun(
    BuildContext context,
    Map<String, dynamic> order, {
    String? customerPhone,
  }) async {
    final orderId = order['id'] as String? ?? '';
    if (orderId.isEmpty) return null;

    final fee = (order['delivery_fee'] as num?)?.toDouble() ?? 0;
    final tip = (order['tip'] as num?)?.toDouble() ?? 0;
    final total = (order['total_amount'] as num?)?.toDouble() ?? 0;
    final isCod = (order['payment_method'] as String? ?? '') == 'cod';
    final address = order['delivery_address'] as String? ?? '';

    final verified = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DeliveryOtpScreen(
          orderId: orderId,
          address: address,
          cashToCollect: isCod ? total : 0,
          fee: fee,
          tip: tip,
          customerPhone: customerPhone ?? '',
        ),
      ),
    );
    if (verified != true) return null;

    final partnerId = SupabaseService.client.auth.currentUser?.id;
    var feeRecorded = fee <= 0;
    if (partnerId != null && fee > 0) {
      try {
        await SupabaseService.client.from('delivery_earnings').insert({
          'partner_id': partnerId,
          'order_id': orderId,
          'amount': fee,
          'note': 'Delivery fee',
        });
        feeRecorded = true;
      } on PostgrestException catch (e) {
        debugPrint('Delivery fee not recorded: ${e.message}');
      } catch (e) {
        debugPrint('Delivery fee not recorded: $e');
      }
    }

    return DeliveryRunReceipt(
      orderId: orderId,
      fee: fee,
      tip: tip,
      cashToCollect: isCod ? total : 0,
      address: address,
      at: DateTime.now(),
      feeRecorded: feeRecorded,
    );
  }
}
