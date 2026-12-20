// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for payment service.

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:supabase/supabase.dart' show FunctionException;

import 'supabase_service.dart';

class RazorpayPaymentResult {
  final bool success;
  final String? paymentId;
  final String? errorMessage;

  const RazorpayPaymentResult.success(this.paymentId)
    : success = true,
      errorMessage = null;

  const RazorpayPaymentResult.failure(this.errorMessage)
    : success = false,
      paymentId = null;
}

class PaymentService {
  static Future<RazorpayPaymentResult> payForCart({
    String? contactPhone,
    String? contactEmail,
    String couponCode = '',
    int walletAmount = 0,
    int tip = 0,
  }) {
    final completer = Completer<RazorpayPaymentResult>();
    final razorpay = Razorpay();
    bool cleanedUp = false;

    String? orderId;

    void cleanup() {
      if (!cleanedUp) {
        cleanedUp = true;
        razorpay.clear();
      }
    }

    void finish(RazorpayPaymentResult result) {
      if (!completer.isCompleted) completer.complete(result);
      cleanup();
    }

    final timeout = Timer(const Duration(minutes: 15), () {
      finish(
        const RazorpayPaymentResult.failure(
          'Payment timed out. If money was taken, it will be matched to '
          'your next attempt.',
        ),
      );
    });

    razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, (
      PaymentSuccessResponse response,
    ) async {
      timeout.cancel();
      try {
        final verifyResponse = await SupabaseService.client.functions.invoke(
          'verify-razorpay-payment',
          body: {
            'order_id': response.orderId,
            'payment_id': response.paymentId,
            'signature': response.signature,
          },
        );
        final valid = verifyResponse.data is Map
            ? verifyResponse.data['valid'] == true
            : false;
        if (valid) {
          finish(RazorpayPaymentResult.success(response.paymentId));
        } else {
          finish(
            const RazorpayPaymentResult.failure(
              'Payment could not be verified. Please try again.',
            ),
          );
        }
      } catch (e) {
        debugPrint('Razorpay payment verification failed: $e');
        finish(
          const RazorpayPaymentResult.failure(
            'Payment could not be verified. Please try again.',
          ),
        );
      }
    });

    razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, (
      PaymentFailureResponse response,
    ) async {
      timeout.cancel();
      final message = response.message ?? 'Payment was not completed.';

      if (orderId != null && !completer.isCompleted) {
        try {
          final claim = await SupabaseService.client.functions.invoke(
            'claim-razorpay-payment',
            body: {'order_id': orderId},
          );
          final paid = claim.data is Map ? claim.data['paid'] == true : false;
          final claimedId = claim.data is Map
              ? claim.data['payment_id'] as String?
              : null;
          if (paid && claimedId != null) {
            finish(RazorpayPaymentResult.success(claimedId));
            return;
          }
        } catch (e) {
          debugPrint('Razorpay payment claim lookup failed: $e');
        }
      }
      finish(RazorpayPaymentResult.failure(message));
    });

    razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, (
      ExternalWalletResponse response,
    ) {
      timeout.cancel();
      finish(
        const RazorpayPaymentResult.failure(
          'External wallet payments are not supported yet.',
        ),
      );
    });

    () async {
      try {
        final orderResponse = await SupabaseService.client.functions.invoke(
          'create-razorpay-order',
          body: {
            'receipt': 'infinity_${DateTime.now().millisecondsSinceEpoch}',
            'coupon_code': couponCode,
            'wallet_amount': walletAmount,
            'tip': tip,
          },
        );
        final data = orderResponse.data as Map;
        orderId = data['order_id'] as String?;
        final options = {
          'key': data['key_id'],
          'amount': data['amount'],
          'order_id': data['order_id'],
          'currency': 'INR',
          'name': 'Infinity',
          'description': 'Order payment',
          if (contactPhone != null || contactEmail != null)
            'prefill': {
              if (contactPhone != null) 'contact': contactPhone,
              if (contactEmail != null) 'email': contactEmail,
            },
        };
        razorpay.open(options);
      } on FunctionException catch (e) {
        timeout.cancel();
        final message = e.details is Map ? e.details['error'] as String? : null;
        finish(
          RazorpayPaymentResult.failure(
            message ?? 'Could not start the payment.',
          ),
        );
      } catch (_) {
        timeout.cancel();
        finish(
          const RazorpayPaymentResult.failure('Could not start the payment.'),
        );
      }
    }();

    return completer.future;
  }
}
