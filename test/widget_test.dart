// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Automated tests for widget test.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:infinity/main.dart';
import 'package:infinity/services/supabase_service.dart';
import 'package:infinity/utils/constants.dart';

void main() {
  testWidgets('App launches with the splash screen', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics && widget.properties.label == 'infinity',
        description: 'the splash wordmark labelled for screen readers',
      ),
      findsOneWidget,
    );
    expect(find.text(AppConstants.tagline), findsOneWidget);
    expect(find.text('Getting your store ready…'), findsOneWidget);

    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(MaterialApp), findsOneWidget);

    SupabaseService.client.auth.stopAutoRefresh();
  });
}
