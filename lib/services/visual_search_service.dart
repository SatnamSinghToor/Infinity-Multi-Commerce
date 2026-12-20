// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for visual search service.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'error_reporter.dart';

class PhotoSearch {
  const PhotoSearch(this.terms, {this.unavailable = false});

  final List<String> terms;

  final bool unavailable;

  static const PhotoSearch none = PhotoSearch(<String>[], unavailable: true);
}

class VisualSearchService {
  VisualSearchService._();

  static const _tooGeneric = {
    'food',
    'ingredient',
    'product',
    'recipe',
    'cuisine',
    'dish',
    'tableware',
    'plant',
    'produce',
    'natural foods',
    'staple food',
    'whole food',
    'superfood',
    'packaging and labeling',
    'plastic',
    'material property',
    'font',
    'rectangle',
    'pattern',
    'material',
    'label',
    'text',
    'brand',
  };

  static const _packWords = {
    'net',
    'weight',
    'ingredients',
    'contains',
    'store',
    'mfg',
    'exp',
    'best',
    'before',
    'price',
    'batch',
    'manufactured',
    'packed',
    'marketed',
    'india',
    'made',
    'with',
    'from',
    'and',
    'the',
    'for',
  };

  static bool modelUnavailable({required int ran, required int failed}) =>
      ran > 0 && failed == ran;

  static Future<PhotoSearch> termsFor(String path) async {
    final terms = <String>[];
    var engines = 0;
    var failed = 0;

    try {
      final input = InputImage.fromFilePath(path);

      engines++;
      final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
      try {
        final text = await recognizer.processImage(input);
        final words =
            RegExp(r'[A-Za-z][A-Za-z\-]{3,}')
                .allMatches(text.text)
                .map((m) => m.group(0)!.toLowerCase())
                .where((w) => !_packWords.contains(w))
                .toSet()
                .toList()
              ..sort((a, b) => b.length.compareTo(a.length));
        terms.addAll(words.take(6));
      } catch (e, stack) {
        failed++;
        debugPrint('Text recognition failed: $e');
        unawaited(ErrorReporter.report(e, stack, source: 'visual_search.text'));
      } finally {
        await recognizer.close();
      }

      engines++;
      final labeler = ImageLabeler(
        options: ImageLabelerOptions(confidenceThreshold: 0.55),
      );
      try {
        final labels = await labeler.processImage(input)
          ..sort((a, b) => b.confidence.compareTo(a.confidence));
        for (final label in labels) {
          final name = label.label.toLowerCase();
          if (!_tooGeneric.contains(name)) terms.add(name);
        }
      } catch (e, stack) {
        failed++;
        debugPrint('Image labelling failed: $e');
        unawaited(
          ErrorReporter.report(e, stack, source: 'visual_search.labels'),
        );
      } finally {
        await labeler.close();
      }
    } catch (e, stack) {
      debugPrint('Photo search failed: $e');
      unawaited(ErrorReporter.report(e, stack, source: 'visual_search'));
      return PhotoSearch.none;
    }

    return PhotoSearch(
      terms,
      unavailable: modelUnavailable(ran: engines, failed: failed),
    );
  }
}
