// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for system bars service.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class SystemBars {
  SystemBars._();

  static const MethodChannel _channel = MethodChannel('infinity/system_bars');

  static DateTime _lastCall = DateTime.fromMillisecondsSinceEpoch(0);

  static double stripHeight = 0;

  static void apply() {
    final now = DateTime.now();
    if (now.difference(_lastCall) < const Duration(seconds: 2)) return;
    _lastCall = now;
    _channel
        .invokeMethod('apply')
        .then((value) {
          if (value is int && value > 0) {
            final dpr = WidgetsBinding
                .instance
                .platformDispatcher
                .views
                .first
                .devicePixelRatio;
            stripHeight = value / dpr;
          }
        })
        .catchError((_) {});
  }
}
