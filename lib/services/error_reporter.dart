// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for error reporter.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'supabase_service.dart';

class ErrorReporter {
  ErrorReporter._();

  static const int maxPerSession = 10;

  static const Duration window = Duration(minutes: 5);

  static const int _maxMessage = 2000;
  static const int _maxStack = 8000;

  static int _sent = 0;
  static final Map<String, DateTime> _lastSeen = {};
  static bool _started = false;

  static void start() {
    if (_started) return;
    _started = true;

    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      previous?.call(details);
      report(details.exception, details.stack, source: 'flutter');
    };

    WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
      report(error, stack, source: 'async');
      return true;
    };

    ErrorWidget.builder = errorWidget;
  }

  static Widget errorWidget(FlutterErrorDetails details) {
    return Container(
      color: const Color(0xFFFDF4E0),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 40, color: Color(0xFFB35A05)),
          const SizedBox(height: 12),
          const Text(
            'Something went wrong on this screen',
            maxLines: 2,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Color(0xFF17181C),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'The rest of the app still works. Go back and open it again.',
            maxLines: 3,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: Color(0xFF7A7D86),
            ),
          ),
          if (kDebugMode) ...[
            const SizedBox(height: 12),
            Text(
              details.exceptionAsString(),
              maxLines: 6,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: Color(0xFFB35A05)),
            ),
          ],
        ],
      ),
    );
  }

  static Future<void> report(
    Object error,
    StackTrace? stack, {
    String source = 'unknown',
  }) async {
    final message = error.toString();
    debugPrint('Infinity error ($source): $message');

    final key = fingerprint(message);
    final now = DateTime.now();
    if (!allow(key, now)) return;
    _sent++;
    _lastSeen[key] = now;

    final userId = SupabaseService.client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      await SupabaseService.client.from('app_errors').insert({
        'user_id': userId,
        'source': source,
        'message': _clip(message, _maxMessage),
        'stack': stack == null ? null : _clip(stack.toString(), _maxStack),
        'platform': Platform.operatingSystem,

        'fingerprint': key,
      });
    } catch (e) {
      debugPrint('Could not report the error: $e');
    }
  }

  static String fingerprint(String message) {
    var text = message.replaceAll(
      RegExp(r'[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}'),
      '<id>',
    );
    text = text.replaceAll(
      RegExp(r'\b(?=[0-9a-fA-F]{4,}\b)(?=[0-9a-fA-F]*[0-9])[0-9a-fA-F]+\b'),
      '<id>',
    );

    text = text.replaceAll(RegExp(r'(<id>[\s-]*)+'), '<id> ');
    text = text.replaceAll(RegExp(r'\d+'), '<n>');
    text = text.replaceAll(RegExp(r'\s+'), ' ');
    return _clip(text.trim(), 200);
  }

  static bool allow(String key, DateTime now) {
    if (_sent >= maxPerSession) return false;
    final last = _lastSeen[key];
    if (last != null && now.difference(last) < window) return false;
    return true;
  }

  @visibleForTesting
  static void resetForTest() {
    _sent = 0;
    _lastSeen.clear();
    _started = false;
  }

  static String _clip(String text, int max) =>
      text.length <= max ? text : '${text.substring(0, max)}…';
}
