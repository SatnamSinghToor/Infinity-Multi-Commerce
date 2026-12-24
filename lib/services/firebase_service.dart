// Author: SatnamSinghToor (ਲਲੋਦਾ) | Firebase backend entry point.

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'firebase_compat.dart';

export 'firebase_compat.dart';

class FirebaseService {
  static bool _initialized = false;

  /// Starts Firebase once. Safe to call more than once.
  static Future<void> initialize() async {
    if (_initialized) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _initialized = true;
    } catch (e) {
      // Tests and unsupported platforms run without Firebase.
      debugPrint('Firebase init skipped: $e');
    }
  }

  static FirebaseCompatClient? _client;

  static FirebaseCompatClient get client => _client ??= FirebaseCompatClient();

  @visibleForTesting
  static set client(FirebaseCompatClient value) => _client = value;

  @visibleForTesting
  static void reset() => _client = null;
}
