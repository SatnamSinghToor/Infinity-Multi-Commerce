// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for delivery proof service.

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase/supabase.dart' show FileOptions, PostgrestException;

import 'supabase_service.dart';

enum DeliveryProofOutcome { completed, cancelled, failed }

class DeliveryProofService {
  const DeliveryProofService._();

  static Future<DeliveryProofOutcome> attempt(
    BuildContext context,
    String orderId,
  ) async {
    final userId = SupabaseService.client.auth.currentUser?.id;
    if (userId == null) return DeliveryProofOutcome.failed;
    final code = TextEditingController();
    XFile? photo;
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Confirm handoff'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: code,
                textCapitalization: TextCapitalization.characters,
                maxLength: 6,
                onChanged: (_) => setDialogState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Customer delivery code',
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await ImagePicker().pickImage(
                    source: ImageSource.camera,
                    imageQuality: 75,
                    maxWidth: 1400,
                  );
                  if (picked != null) setDialogState(() => photo = picked);
                },
                icon: const Icon(Icons.camera_alt_outlined),
                label: Text(
                  photo == null ? 'Take delivery photo' : 'Photo captured',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text(
                'Cancel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            FilledButton(
              onPressed: code.text.trim().length == 6 && photo != null
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
              child: const Text(
                'Complete delivery',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
    if (submitted != true || photo == null) {
      code.dispose();
      return DeliveryProofOutcome.cancelled;
    }
    try {
      final path =
          '$userId/$orderId/${DateTime.now().millisecondsSinceEpoch}.jpg';
      await SupabaseService.client.storage
          .from('delivery-proofs')
          .uploadBinary(
            path,
            await photo!.readAsBytes(),
            fileOptions: const FileOptions(contentType: 'image/jpeg'),
          );
      final result = await SupabaseService.client.rpc(
        'complete_delivery_with_proof',
        params: {
          'p_order_id': orderId,
          'p_code': code.text.trim(),
          'p_photo_path': path,
        },
      );
      return result == true
          ? DeliveryProofOutcome.completed
          : DeliveryProofOutcome.failed;
    } catch (e) {
      debugPrint(
        'Delivery proof failed: ${e is PostgrestException ? e.message : e}',
      );
      return DeliveryProofOutcome.failed;
    } finally {
      code.dispose();
    }
  }
}
