// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T09:00:00Z | Description: Uploads delivery proof and completes a run against the server.

import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:supabase/supabase.dart' show FileOptions, PostgrestException;

import 'supabase_service.dart';

enum DeliveryVerificationResult {
  completed,
  wrongCode,
  missingPhoto,
  notActive,
  failed,
}

class DeliveryVerificationService {
  const DeliveryVerificationService._();

  /// Uploads the handover photo, then lets the `complete_delivery_with_proof`
  /// function decide whether the code is right. The client never marks an
  /// order delivered on its own.
  static Future<DeliveryVerificationResult> submit({
    required String orderId,
    required String code,
    required Uint8List photo,
  }) async {
    final userId = SupabaseService.client.auth.currentUser?.id;
    if (userId == null) return DeliveryVerificationResult.notActive;
    final trimmed = code.trim().toUpperCase();
    if (trimmed.length < 4) return DeliveryVerificationResult.wrongCode;

    final path =
        '$userId/$orderId/${DateTime.now().millisecondsSinceEpoch}.jpg';
    try {
      await SupabaseService.client.storage
          .from('delivery-proofs')
          .uploadBinary(
            path,
            photo,
            fileOptions: const FileOptions(contentType: 'image/jpeg'),
          );
    } catch (e) {
      debugPrint('Delivery photo upload failed: $e');
      return DeliveryVerificationResult.failed;
    }

    try {
      final done = await SupabaseService.client.rpc(
        'complete_delivery_with_proof',
        params: {
          'p_order_id': orderId,
          'p_code': trimmed,
          'p_photo_path': path,
        },
      );
      return done == true
          ? DeliveryVerificationResult.completed
          : DeliveryVerificationResult.failed;
    } on PostgrestException catch (e) {
      debugPrint('Delivery verification failed: ${e.message}');
      final message = e.message.toLowerCase();
      if (message.contains('code')) return DeliveryVerificationResult.wrongCode;
      if (message.contains('photo')) {
        return DeliveryVerificationResult.missingPhoto;
      }
      if (message.contains('assigned') || message.contains('out for')) {
        return DeliveryVerificationResult.notActive;
      }
      return DeliveryVerificationResult.failed;
    } catch (e) {
      debugPrint('Delivery verification failed: $e');
      return DeliveryVerificationResult.failed;
    }
  }
}
