// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for product description service.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase/supabase.dart' show FunctionException;

import 'error_reporter.dart';
import 'supabase_service.dart';

class ProductDescriptionAi {
  ProductDescriptionAi._();

  static const String functionName = 'generate-product-description';

  static const int minWords = 700;
  static const int maxWords = 1500;

  static const Duration timeout = Duration(seconds: 130);

  static const int _minStubWords = 12;

  static int countWords(String text) => wordsOf(text).length;

  static List<String> wordsOf(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const <String>[];
    return trimmed
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList(growable: false);
  }

  static String capToMax(String text, {int? max}) {
    final limit = max ?? maxWords;

    if (countWords(text) <= limit) return text.trim();
    final kept = <String>[];
    var used = 0;
    for (final raw in text.trim().split(RegExp(r'\n+'))) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      final size = countWords(line);
      if (used + size <= limit) {
        kept.add(line);
        used += size;
        continue;
      }
      final room = limit - used;
      if (room >= _minStubWords) {
        kept.add(wordsOf(line).take(room).join(' '));
      }
      break;
    }
    var out = kept.join('\n\n');
    final end = lastSentenceEnd(out);
    if (end > 0) {
      final shorter = out.substring(0, end).trim();
      if (countWords(shorter) >= minWords) out = shorter;
    }
    return out;
  }

  static int lastSentenceEnd(String text) {
    final from = text.length > 600 ? text.length - 600 : 0;
    for (var i = text.length - 1; i >= from; i--) {
      final c = text[i];
      if (c != '.' && c != '!' && c != '?' && c != '\u0964') continue;
      var j = i + 1;
      if (j < text.length) {
        final next = text[j];
        if (next == '"' || next == '\'' || next == ')' || next == ']') j++;
      }
      if (j >= text.length) return i + 1;
      final after = text[j];
      if (after == ' ' || after == '\n' || after == '\t') return i + 1;
    }
    return -1;
  }

  static Future<ProductDescriptionDraft> write({
    required String name,
    String category = '',
    String unit = '',
    String notes = '',
    String store = '',
  }) async {
    if (name.trim().isEmpty) {
      throw const ProductDescriptionFailure(
        ProductDescriptionProblem.needName,
        message: 'A product name is needed to write from.',
      );
    }
    if (SupabaseService.client.auth.currentUser == null) {
      throw const ProductDescriptionFailure(
        ProductDescriptionProblem.notSignedIn,
      );
    }

    final stopwatch = Stopwatch()..start();
    try {
      final response = await SupabaseService.client.functions
          .invoke(
            functionName,
            body: <String, dynamic>{
              'name': name.trim(),
              'category': category.trim(),
              'unit': unit.trim(),
              'description': notes.trim(),
              'store': store.trim(),

              'minWords': minWords,
              'maxWords': maxWords,
            },
          )
          .timeout(timeout);
      final draft = draftFrom(response.data);
      final ms = stopwatch.elapsedMilliseconds;
      final by = draft.fromModel ? 'model' : 'via ${draft.fallbackReason}';
      final passes = '${draft.passes} ${draft.passes == 1 ? 'pass' : 'passes'}';
      debugPrint(
        'ai description: ${draft.words} words in ${ms}ms ($by, $passes)',
      );
      return draft;
    } on ProductDescriptionFailure {
      rethrow;
    } on TimeoutException {
      throw const ProductDescriptionFailure(ProductDescriptionProblem.timedOut);
    } on FunctionException catch (e) {
      throw failureFrom(e);
    } on Exception catch (e) {
      unawaited(ErrorReporter.report(e, null, source: 'ai_description'));
      throw ProductDescriptionFailure(problemFor(e), detail: '$e');
    }
  }

  static ProductDescriptionDraft draftFrom(Object? data) {
    final map = asMap(data);
    if (map == null) {
      throw ProductDescriptionFailure(
        ProductDescriptionProblem.unreachable,
        detail: preview(data),
      );
    }
    final error = map['error'];
    if (error != null) {
      throw ProductDescriptionFailure(
        ProductDescriptionProblem.refused,
        message: '$error',
      );
    }
    final description = (map['description']?.toString() ?? '').trim();
    if (description.isEmpty) {
      throw const ProductDescriptionFailure(ProductDescriptionProblem.empty);
    }
    final capped = capToMax(description);
    final words = countWords(capped);
    final reason = (map['fallback_reason']?.toString() ?? '').trim();
    return ProductDescriptionDraft(
      description: capped,
      highlights: highlightsFrom(map['highlights']),
      words: words,
      inRange: words >= minWords,
      shortBy: words < minWords ? minWords - words : 0,
      fromModel: map['model'] != 'infinity-composed' && map['fallback'] != true,

      fallbackReason: reason == '' ? 'no_key' : reason,
      passes: map['passes'] is int ? map['passes'] as int : 1,
    );
  }

  static Map<String, dynamic>? asMap(Object? data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data is String) {
      final trimmed = data.trim();
      if (trimmed.isEmpty || !trimmed.startsWith('{')) return null;
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } on FormatException {
        return null;
      }
    }
    return null;
  }

  static List<String> highlightsFrom(Object? raw) {
    if (raw is! List) return const <String>[];
    final out = <String>[];
    final seen = <String>{};
    for (final item in raw) {
      final text = highlightText('${item ?? ''}');

      if (text.length < 3) continue;
      final key = text.toLowerCase();
      if (seen.add(key)) out.add(text);
      if (out.length == 8) break;
    }
    return out;
  }

  static String highlightText(String raw) {
    var text = raw.replaceAll('\n', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    text = text.replaceFirst(RegExp(r'^[-*\u2022]\s*'), '');
    text = text.replaceFirst(RegExp(r'^\d+[.)]\s*'), '');
    text = text.replaceAll(RegExp(r'[*_`]'), '').trim();
    if (text.length > 70) text = '${text.substring(0, 69).trimRight()}\u2026';
    return text;
  }

  static ProductDescriptionFailure failureFrom(FunctionException e) =>
      failureFor(e.status, e.details);

  @visibleForTesting
  static ProductDescriptionFailure failureFor(int status, Object? raw) {
    final details = asMap(raw) ?? raw;
    String? code;
    String? message;
    if (details is Map) {
      code = details['code']?.toString();
      message = details['error']?.toString();
    }

    final text = details is String ? preview(details) : null;
    var problem = ProductDescriptionProblem.refused;
    if (code == 'AI_AUTH' || status == 401) {
      problem = ProductDescriptionProblem.notSignedIn;
    } else if (code == 'AI_RATE_LIMIT' ||
        code == 'AI_PROVIDER_LIMIT' ||
        status == 429) {
      problem = ProductDescriptionProblem.rateLimited;
    } else if (status == 404 || code == 'NOT_FOUND') {
      problem = ProductDescriptionProblem.notDeployed;
    } else if (code == 'AI_EMPTY') {
      problem = ProductDescriptionProblem.empty;
    } else if (code == 'AI_INTERNAL') {
      problem = ProductDescriptionProblem.crashed;
    } else if (code == 'AI_BAD_KEY' ||
        code == 'AI_BAD_ADDRESS' ||
        code == 'AI_BAD_REQUEST') {
      problem = ProductDescriptionProblem.misconfigured;
    } else if (code == 'AI_TIMEOUT') {
      problem = ProductDescriptionProblem.timedOut;
    } else if (status >= 500) {
      problem = ProductDescriptionProblem.unavailable;
    }
    return ProductDescriptionFailure(
      problem,
      message: message,
      detail: text,
      status: status,
    );
  }

  static ProductDescriptionProblem problemFor(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('failed host lookup') ||
        text.contains('socketexception') ||
        text.contains('clientexception') ||
        text.contains('connection')) {
      return ProductDescriptionProblem.offline;
    }
    return ProductDescriptionProblem.unavailable;
  }

  static String preview(Object? data) {
    final text = '${data ?? ''}'.replaceAll('\n', ' ').trim();
    return text.length > 200 ? '${text.substring(0, 200)}\u2026' : text;
  }
}

class ProductDescriptionDraft {
  const ProductDescriptionDraft({
    required this.description,
    required this.highlights,
    required this.words,
    required this.inRange,
    this.shortBy = 0,
    this.fromModel = true,
    this.fallbackReason = '',
    this.passes = 1,
  });

  final String description;

  final List<String> highlights;

  final int words;

  final bool inRange;

  final int shortBy;

  final bool fromModel;

  final String fallbackReason;

  final int passes;
}

enum ProductDescriptionProblem {
  offline,

  timedOut,

  notSignedIn,

  notDeployed,

  rateLimited,

  misconfigured,

  crashed,

  unavailable,

  unreachable,

  refused,

  empty,

  needName,
}

class ProductDescriptionFailure implements Exception {
  const ProductDescriptionFailure(
    this.problem, {
    this.message,
    this.detail,
    this.status,
  });

  final ProductDescriptionProblem problem;
  final String? message;
  final String? detail;

  final int? status;

  @override
  String toString() {
    final parts = [
      problem.name,
      if (status != null) '$status',
      if (message != null) message!,
      if (detail != null) '($detail)',
    ];
    return 'ProductDescriptionFailure(${parts.join(' ')})';
  }
}
