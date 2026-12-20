// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Automated tests for home sections test.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  test("home's All tab is built as slivers, not one box", () {
    final src = read('lib/widgets/home_all_sections.dart');
    expect(src, contains('class HomeAllSections {'));
    expect(src, contains('static List<Widget> slivers(BuildContext context)'));
    expect(
      src,
      isNot(contains('class HomeAllSections extends StatelessWidget')),
    );

    expect('SliverGrid.count('.allMatches(src).length, 3);
  });

  test('the home page spreads those slivers into its own scroll view', () {
    final src = read('lib/screens/home_screen.dart');
    expect(src, contains('...HomeAllSections.slivers(context)'));
    expect(
      src,
      isNot(contains('SliverToBoxAdapter(child: HomeAllSections())')),
    );
  });

  test('a shelf sizes its cells the same whether box or sliver', () {
    final src = read('lib/widgets/home_all_sections.dart');
    expect(src, contains('static (double, double) _cellSize('));

    expect('_cellSize('.allMatches(src).length, greaterThanOrEqualTo(3));
    expect(src, contains('SliverGrid.count('));

    expect(src, contains('GridView.count('));
  });
}
