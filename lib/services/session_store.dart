// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for session store.

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SessionStore {
  SessionStore({
    FlutterSecureStorage? secure,
    Future<SharedPreferences> Function()? prefs,
  }) : _secure =
           secure ??
           const FlutterSecureStorage(
             iOptions: IOSOptions(
               accessibility: KeychainAccessibility.first_unlock_this_device,
             ),
           ),
       _prefs = prefs ?? SharedPreferences.getInstance;

  static const key = 'supabase_session';

  final FlutterSecureStorage _secure;
  final Future<SharedPreferences> Function() _prefs;

  Future<void> write(String json) async {
    try {
      await _secure.write(key: key, value: json);
    } catch (e) {
      debugPrint('Saving session failed: $e');
    }
  }

  Future<void> clear() async {
    try {
      await _secure.delete(key: key);
    } catch (e) {
      debugPrint('Clearing session failed: $e');
    }
    await _removeLegacy();
  }

  Future<String?> read() async {
    String? stored;
    try {
      stored = await _secure.read(key: key);
    } catch (e) {
      debugPrint('Reading session failed: $e');
    }
    if (stored != null) return stored;

    final legacy = await _readLegacy();
    if (legacy == null) return null;
    await write(legacy);
    await _removeLegacy();
    return legacy;
  }

  Future<String?> _readLegacy() async {
    try {
      return (await _prefs()).getString(key);
    } catch (_) {
      return null;
    }
  }

  Future<void> _removeLegacy() async {
    try {
      final prefs = await _prefs();
      if (prefs.containsKey(key)) await prefs.remove(key);
    } catch (e) {
      debugPrint('Removing legacy session failed: $e');
    }
  }
}
