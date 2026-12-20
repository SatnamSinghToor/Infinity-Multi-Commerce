// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for admin bg removal screen.

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase/supabase.dart' show FileOptions;

import '../../services/background_removal_service.dart';
import '../../services/supabase_service.dart';
import '../../utils/constants.dart';
import '../../utils/safe_state.dart';
import '../../widgets/gradient_app_bar.dart';

class AdminBgRemovalScreen extends StatefulWidget {
  const AdminBgRemovalScreen({super.key});

  @override
  State<AdminBgRemovalScreen> createState() => _AdminBgRemovalScreenState();
}

class _AdminBgRemovalScreenState extends State<AdminBgRemovalScreen> {
  bool _running = false;
  bool _cancelled = false;
  int _total = 0;
  int _processed = 0;
  int _updated = 0;
  int _skipped = 0;
  int _failed = 0;
  final List<String> _logs = [];

  void _log(String msg) {
    safeSetState(() {
      _logs.insert(0, msg);
      if (_logs.length > 200) _logs.removeLast();
    });
  }

  Future<void> _startBatch() async {
    if (_running) return;
    safeSetState(() {
      _running = true;
      _cancelled = false;
      _total = 0;
      _processed = 0;
      _updated = 0;
      _skipped = 0;
      _failed = 0;
      _logs.clear();
    });

    try {
      final adminId = SupabaseService.client.auth.currentUser?.id;
      if (adminId == null) {
        _log('Not signed in - sign in as an admin and try again.');
        return;
      }
      final rows = await SupabaseService.client
          .from('products')
          .select('id, name, image_url')
          .not('image_url', 'is', null);

      final products = List<Map<String, dynamic>>.from(rows);
      safeSetState(() => _total = products.length);
      _log('Found ${products.length} products with images.');

      final tempDir = await getTemporaryDirectory();

      for (final row in products) {
        if (_cancelled || !mounted) {
          _log('Cancelled by user.');
          break;
        }

        final id = row['id'].toString();
        final name = (row['name'] as String?) ?? id;
        final url = (row['image_url'] as String?)?.trim() ?? '';

        if (url.isEmpty || url.contains('/bg-removed/')) {
          safeSetState(() {
            _processed++;
            _skipped++;
          });
          _log('Skipped: $name (already processed or empty)');
          continue;
        }

        File? tempFile;
        try {
          final resp = await http.get(Uri.parse(url));
          if (resp.statusCode != 200 || resp.bodyBytes.isEmpty) {
            throw Exception('HTTP ${resp.statusCode}');
          }

          tempFile = File('${tempDir.path}/bg_tmp_$id.jpg');
          await tempFile.writeAsBytes(resp.bodyBytes);

          final pngBytes = await BackgroundRemovalService.removeBackground(
            tempFile.path,
          );
          if (pngBytes == null || pngBytes.isEmpty) {
            safeSetState(() {
              _processed++;
              _skipped++;
            });
            _log('Skipped: $name (no subject detected)');
            continue;
          }

          final storagePath = '$adminId/bg-removed/$id.png';
          await SupabaseService.client.storage
              .from('product-images')
              .uploadBinary(
                storagePath,
                pngBytes,
                fileOptions: const FileOptions(
                  contentType: 'image/png',
                  upsert: true,
                ),
              );

          final publicUrl = SupabaseService.client.storage
              .from('product-images')
              .getPublicUrl(storagePath);

          await SupabaseService.client
              .from('products')
              .update({'image_url': publicUrl})
              .eq('id', id);

          safeSetState(() {
            _processed++;
            _updated++;
          });
          _log('Updated: $name');
        } catch (e) {
          safeSetState(() {
            _processed++;
            _failed++;
          });
          _log('Failed: $name ($e)');
        } finally {
          if (tempFile != null && await tempFile.exists()) {
            await tempFile.delete().catchError((_) => tempFile!);
          }
        }
      }
    } catch (e) {
      _log('Error loading products: $e');
    } finally {
      safeSetState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final supported = BackgroundRemovalService.isSupported;
    final progress = _total > 0 ? _processed / _total : 0.0;

    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      appBar: GradientAppBar(
        title: const Text(
          'Batch Background Removal',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Iconsax.magic_star_copy,
                        color: AppConstants.primaryColor,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'ML Kit Background Remover',
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    supported
                        ? 'Downloads each product photo, removes its background on-device, and uploads a transparent PNG back to Supabase.'
                        : 'On-device ML Kit subject segmentation is only supported on Android devices.',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      color: AppConstants.textSecondaryColor,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: (!supported || _running)
                              ? null
                              : _startBatch,
                          icon: const Icon(Iconsax.magicpen_copy),
                          label: Text(
                            _running
                                ? 'Processing...'
                                : 'Remove All Backgrounds',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppConstants.primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      if (_running) ...[
                        const SizedBox(width: 10),
                        OutlinedButton(
                          onPressed: () =>
                              safeSetState(() => _cancelled = true),
                          child: const Text(
                            'Stop',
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
            if (_total > 0) ...[
              const SizedBox(height: 14),
              LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 8),
              Text(
                '$_processed / $_total  •  Updated: $_updated  •  Skipped: $_skipped  •  Failed: $_failed',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: _logs.isEmpty
                    ? Center(
                        child: Text(
                          'Tap "Remove All Backgrounds" to begin.',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: AppConstants.textSecondaryColor,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _logs.length,
                        itemBuilder: (_, i) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text(
                            _logs[i],
                            style: GoogleFonts.poppins(fontSize: 12),
                          ),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
