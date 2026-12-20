// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Automated tests for visual search test.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:infinity/services/visual_search_service.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  test('the phone is only unusable when every engine that ran threw', () {
    expect(VisualSearchService.modelUnavailable(ran: 2, failed: 2), isTrue);
    expect(VisualSearchService.modelUnavailable(ran: 1, failed: 1), isTrue);

    expect(VisualSearchService.modelUnavailable(ran: 2, failed: 1), isFalse);
    expect(VisualSearchService.modelUnavailable(ran: 2, failed: 0), isFalse);

    expect(VisualSearchService.modelUnavailable(ran: 0, failed: 0), isFalse);
  });

  test('an empty result can say why it is empty', () {
    expect(PhotoSearch.none.terms, isEmpty);
    expect(PhotoSearch.none.unavailable, isTrue);
    expect(const PhotoSearch(['milk']).unavailable, isFalse);
    expect(const PhotoSearch(['milk']).terms, ['milk']);
  });

  test('the service hands back the terms and the doubt together', () {
    final service = read('lib/services/visual_search_service.dart');

    expect(service, contains('Future<PhotoSearch> termsFor('));
    expect(service, contains('modelUnavailable(ran: engines, failed: failed)'));
    expect(service, contains('var engines = 0;'));

    expect(service, contains('ErrorReporter.report('));
    expect(service, contains("source: 'visual_search.text'"));
    expect(service, contains("source: 'visual_search.labels'"));
  });

  test('the screen says so when the photo could not be read at all', () {
    final screen = read('lib/screens/search_screen.dart');

    expect(screen, contains('if (result.unavailable)'));
    expect(screen, contains('for (final term in result.terms)'));

    expect(screen, contains('l10n.searchScannerFailed'));
    expect(screen, contains('l10n.searchNoMatch'));
    final arb = read('lib/l10n/app_en.arb');
    expect(arb, contains('one-time download'));

    expect(arb, contains('Try a clearer picture'));
  });

  test('the seller side still waits for its model', () {
    final removal = read('lib/services/background_removal_service.dart');

    expect(removal, contains('modelPending'));
    expect(removal, contains("text.contains('download')"));
    expect(removal, contains('attempt < 4'));
  });
}
