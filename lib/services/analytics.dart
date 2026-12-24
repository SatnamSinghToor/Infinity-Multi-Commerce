// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for analytics.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'firebase_service.dart';

class Analytics {
  Analytics._();

  static const Map<String, Set<String>> catalog = {
    'app_open': {},

    'product_view': {'product_id'},

    'add_to_cart': {'product_id', 'quantity'},

    'search': {'term', 'results'},

    'checkout_started': {'items', 'subtotal'},

    'order_placed': {'total', 'items', 'payment', 'coupon'},

    'coupon_failed': {'code', 'reason'},
  };

  static const int maxPerSession = 200;

  static const int maxTextLength = 60;

  static int _sent = 0;
  static bool _started = false;

  static void start() {
    if (_started) return;
    _started = true;
    log('app_open');
  }

  @visibleForTesting
  static int get accepted => _sent;

  @visibleForTesting
  static Map<String, Object?> cleanProps(
    String name,
    Map<String, Object?> props,
  ) {
    final allowed = catalog[name];
    if (allowed == null) return const {};
    final clean = <String, Object?>{};
    for (final entry in props.entries) {
      if (!allowed.contains(entry.key)) continue;
      final value = entry.value;
      if (value == null) continue;
      if (value is String) {
        clean[entry.key] = clip(value);
      } else if (value is num || value is bool) {
        clean[entry.key] = value;
      }
    }
    return clean;
  }

  static void log(String name, [Map<String, Object?> props = const {}]) {
    if (!catalog.containsKey(name)) return;
    if (_sent >= maxPerSession) return;
    _sent++;
    unawaited(_send(name, cleanProps(name, props)));
  }

  static Future<void> _send(String name, Map<String, Object?> props) async {
    try {
      final userId = FirebaseService.client.auth.currentUser?.id;
      if (userId == null) return;

      await FirebaseService.client.from('app_events').insert({
        'user_id': userId,
        'name': name,
        'props': props,
        'platform': Platform.operatingSystem,
      });
    } catch (e) {
      debugPrint('Could not record the event: $e');
    }
  }

  static String clip(String text) => text.length <= maxTextLength
      ? text
      : '${text.substring(0, maxTextLength)}…';

  @visibleForTesting
  static void resetForTest() {
    _sent = 0;
    _started = false;
  }
}
