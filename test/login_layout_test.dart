// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Automated tests for login layout test.

import 'package:material_ui/material_ui.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'package:infinity/providers/auth_provider.dart';
import 'package:infinity/providers/product_provider.dart';
import 'package:infinity/screens/auth/login_screen.dart';
import 'package:infinity/services/supabase_service.dart';

Widget _host() => MultiProvider(
  providers: [
    ChangeNotifierProvider(create: (_) => AuthProvider()),

    ChangeNotifierProvider(create: (_) => ProductProvider(autoload: false)),
  ],
  child: const MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,

    home: TickerMode(enabled: false, child: LoginScreen()),
  ),
);

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SupabaseService.client;
  });

  tearDown(() => SupabaseService.client.auth.stopAutoRefresh());

  Future<void> pumpLogin(WidgetTester tester) async {
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    SupabaseService.client.auth.stopAutoRefresh();
  }

  testWidgets('the page stacks in one order, with nothing overlapping', (
    tester,
  ) async {
    await pumpLogin(tester);

    expect(tester.takeException(), isNull);

    final skip = find.text('Skip');
    final heading = find.text('Welcome Back!');
    final button = find.text('Sign In');
    final smallPrint = find.textContaining('By continuing', findRichText: true);

    expect(skip, findsOneWidget);
    expect(heading, findsOneWidget);
    expect(button, findsOneWidget);
    expect(smallPrint, findsOneWidget);

    expect(
      tester.getBottomLeft(skip).dy,
      lessThanOrEqualTo(tester.getTopLeft(heading).dy),
    );

    expect(
      tester.getBottomLeft(heading).dy,
      lessThan(tester.getTopLeft(button).dy),
    );
    expect(
      tester.getBottomLeft(button).dy,
      lessThanOrEqualTo(tester.getTopLeft(smallPrint).dy),
    );
  });

  testWidgets('the fields fit the page and sit above the button', (
    tester,
  ) async {
    await pumpLogin(tester);

    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(2));
    expect(tester.takeException(), isNull);

    final page = tester.getRect(find.byType(LoginScreen));
    final button = tester.getTopLeft(find.text('Sign In')).dy;
    for (var i = 0; i < 2; i++) {
      final field = tester.getRect(fields.at(i));
      expect(field.left, greaterThanOrEqualTo(page.left));
      expect(
        field.right,
        lessThanOrEqualTo(page.right),
        reason: 'a field never runs off the page',
      );
      expect(
        field.bottom,
        lessThan(button),
        reason: 'the fields come before the button',
      );
    }
  });
}
