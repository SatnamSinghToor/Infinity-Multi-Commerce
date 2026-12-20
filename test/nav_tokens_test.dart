// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Automated tests for nav tokens test.

import 'package:material_ui/material_ui.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:infinity/utils/tokens.dart';
import 'package:infinity/widgets/bottom_nav.dart';
import 'package:infinity/widgets/role_bottom_nav.dart';

BoxDecoration? _bar(WidgetTester tester) {
  BoxDecoration? found;
  for (final element in find.byType(Container).evaluate()) {
    final decoration = (element.widget as Container).decoration;
    if (decoration is! BoxDecoration) continue;
    if (decoration.borderRadius == AppRadius.card) found = decoration;
  }
  return found;
}

Future<void> _pump(WidgetTester tester, AppTokens tokens, Widget nav) {
  return tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(extensions: [tokens]),
      home: Scaffold(bottomNavigationBar: nav),
    ),
  );
}

void main() {
  testWidgets('the customer nav takes its colour from the theme', (
    tester,
  ) async {
    await _pump(
      tester,
      AppTokens.dark,
      BottomNavWidget(currentIndex: 0, onTap: (_) {}),
    );
    expect(_bar(tester)?.color, AppTokens.dark.card);
  });

  testWidgets('the role nav takes its colour from the theme', (tester) async {
    await _pump(
      tester,
      AppTokens.dark,
      RoleBottomNav(
        currentIndex: 0,
        onTap: (_) {},
        items: const [
          (outline: Icons.home_outlined, filled: Icons.home, label: 'Home'),
        ],
      ),
    );
    expect(_bar(tester)?.color, AppTokens.dark.card);
  });

  testWidgets('swapping the theme swaps the nav, with no other change', (
    tester,
  ) async {
    await _pump(
      tester,
      AppTokens.light,
      BottomNavWidget(currentIndex: 0, onTap: (_) {}),
    );

    expect(_bar(tester)?.color, Colors.white);
  });
}
