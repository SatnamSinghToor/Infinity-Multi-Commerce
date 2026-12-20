// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for upi apps service.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class InstalledUpiApp {
  final String package;
  final String label;
  final Uint8List? icon;

  const InstalledUpiApp({
    required this.package,
    required this.label,
    this.icon,
  });
}

class PaymentChoice {
  PaymentChoice._();

  static List<InstalledUpiApp> apps = const [];

  static List<InstalledUpiApp> get list => apps.isEmpty
      ? const [InstalledUpiApp(package: 'upi', label: 'UPI')]
      : apps;

  static int index = 0;

  static bool chosen = false;

  static bool useWallet = false;

  static bool _loaded = false;

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    apps = await UpiAppsService.installed();
  }

  static List<String> get _codes => [
    for (final _ in list) 'upi',
    'card',
    'cod',
  ];

  static int get _clamped => index.clamp(0, _codes.length - 1);

  static String get code => _codes[_clamped];

  static String get label {
    final i = _clamped;
    if (i < list.length) {
      final app = list[i];
      return app.package == 'upi' ? app.label : '${app.label} UPI';
    }
    return i == list.length ? 'Card' : 'Cash on Delivery';
  }

  static Uint8List? get icon =>
      _clamped < list.length ? list[_clamped].icon : null;
}

class UpiAppsService {
  static const MethodChannel _channel = MethodChannel('infinity/upi_apps');

  static Future<List<InstalledUpiApp>> installed() async {
    try {
      final rows = await _channel.invokeListMethod<Map<dynamic, dynamic>>(
        'list',
      );
      final apps = <InstalledUpiApp>[];
      for (final row in (rows ?? const <Map<dynamic, dynamic>>[])) {
        final package = row['package'] as String? ?? '';
        if (package.isEmpty) continue;
        Uint8List? iconBytes;
        try {
          final encoded = (row['icon'] as String? ?? '').trim();
          if (encoded.isNotEmpty) {
            iconBytes = base64Decode(encoded.replaceAll(RegExp(r'\s'), ''));
          }
        } catch (_) {
          iconBytes = null;
        }
        apps.add(
          InstalledUpiApp(
            package: package,
            label: row['label'] as String? ?? package,
            icon: iconBytes,
          ),
        );
      }
      debugPrint(
        '[upi] ${apps.length} apps: '
        '${apps.map((a) => a.label).join(', ')}',
      );
      return apps;
    } catch (e) {
      debugPrint('[upi] list failed: $e');

      return const <InstalledUpiApp>[];
    }
  }
}
