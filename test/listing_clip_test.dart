// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T21:10:00Z | Description: Automated tests for listing clip test.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  // Screens that scroll their own grid of product cards. The card paints a
  // button that overhangs its cell, so a viewport that refuses to clip lets
  // the cards ride up over the header and the status bar while scrolling.
  const scrollingGrids = [
    'lib/screens/category_listing_screen.dart',
    'lib/screens/deals_screen.dart',
    'lib/screens/wishlist_screen.dart',
  ];

  test('a grid of cards never opts out of clipping', () {
    for (final path in scrollingGrids) {
      final source = read(path);
      expect(source, contains('GridView'));
      expect(
        source,
        isNot(contains('clipBehavior: Clip.none')),
        reason: '$path lets scrolled cards paint outside the viewport',
      );
    }
  });

  test('the category listing keeps its header above the grid', () {
    final source = read('lib/screens/category_listing_screen.dart');
    final header = source.indexOf('ListingHeader(');
    final grid = source.indexOf('GridView.builder(');

    expect(header, isNonNegative);
    expect(grid, greaterThan(header));
    // The header sits in the column and the grid fills the space under it, so
    // the grid has no reason to scroll over the header.
    expect(source, contains('Expanded(child: _buildContent())'));
  });
}
