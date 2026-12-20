// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for search history.

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SearchHistory {
  const SearchHistory._();

  static const _key = 'search_history_terms';
  static const _max = 8;

  static Future<List<String>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_key) ?? const [];
    } catch (e) {
      debugPrint('Loading search history failed: $e');
      return const [];
    }
  }

  static Future<List<String>> add(String term) async {
    final trimmed = term.trim();
    if (trimmed.isEmpty) return load();
    final current = await load();
    final next = [
      trimmed,
      ...current.where((t) => t.toLowerCase() != trimmed.toLowerCase()),
    ].take(_max).toList();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, next);
    } catch (e) {
      debugPrint('Saving search history failed: $e');
    }
    return next;
  }

  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (e) {
      debugPrint('Clearing search history failed: $e');
    }
  }
}
