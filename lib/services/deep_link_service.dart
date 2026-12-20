// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for deep link service.

import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../screens/auth/reset_password_screen.dart';
import 'push_service.dart';

class DeepLinkService {
  const DeepLinkService._();

  static final AppLinks _appLinks = AppLinks();
  static StreamSubscription<Uri>? _sub;
  static bool _started = false;
  static bool _appReady = false;
  static final List<Uri> _pendingUris = [];

  static Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      final initial = await _appLinks.getInitialLink();
      if (initial != null) await _handle(initial);
    } catch (e) {
      debugPrint('Initial deep link failed: $e');
    }
    _sub = _appLinks.uriLinkStream.listen(
      _handle,
      onError: (Object e) => debugPrint('Deep link stream error: $e'),
    );
  }

  static void markAppReady() {
    _appReady = true;
    for (final uri in _pendingUris) {
      unawaited(_handle(uri));
    }
    _pendingUris.clear();
  }

  static Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _started = false;
    _appReady = false;
    _pendingUris.clear();
  }

  static Future<void> _handle(Uri uri) async {
    if (uri.host != 'reset-password') return;

    if (!_appReady) {
      _pendingUris.add(uri);
      return;
    }

    final context = PushService.navigatorKey?.currentContext;
    if (context == null) return;
    try {
      final auth = context.read<AuthProvider>();
      final isRecovery = await auth.completeAuthCallback(uri);
      if (!isRecovery || !context.mounted) return;
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const ResetPasswordScreen()));
    } catch (e) {
      debugPrint('Handling reset-password link failed: $e');
    }
  }
}
