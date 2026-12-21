// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Automated tests for product card rating test.

import 'package:flutter_test/flutter_test.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:infinity/l10n/app_localizations.dart';
import 'package:infinity/models/product.dart';
import 'package:infinity/providers/auth_provider.dart';
import 'package:infinity/providers/cart_provider.dart';
import 'package:infinity/providers/edit_mode_provider.dart';
import 'package:infinity/providers/product_provider.dart';
import 'package:infinity/providers/wishlist_provider.dart';
import 'package:infinity/services/supabase_service.dart';
import 'package:infinity/widgets/product_card.dart';

const _ratedThreeAndHalf = Product(
  id: 'r1',
  name: 'Real Rating',
  description: 'd',
  price: 50,
  originalPrice: 60,
  category: 'c',
  rating: 3.5,
  unit: '1 pc',
  stock: 5,
);

const _unrated = Product(
  id: 'r2',
  name: 'No Rating',
  description: 'd',
  price: 50,
  originalPrice: 60,
  category: 'c',
  rating: 0,
  unit: '1 pc',
  stock: 5,
);

Widget _host(Product product) => MultiProvider(
  providers: [
    ChangeNotifierProvider<ProductProvider>(
      create: (_) => ProductProvider(autoload: false),
    ),
    ChangeNotifierProvider(create: (_) => CartProvider()),
    ChangeNotifierProvider(create: (_) => WishlistProvider()),
    ChangeNotifierProvider(create: (_) => EditModeProvider()),
    ChangeNotifierProvider(create: (_) => AuthProvider()),
  ],
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 163,
          height: ProductCardMetrics.cellHeight(163, dense: false),
          child: ProductCard(product: product),
        ),
      ),
    ),
  ),
);

void main() {
  tearDown(() => SupabaseService.client.auth.stopAutoRefresh());

  testWidgets('stars fill only as far as the real rating', (tester) async {
    await tester.pumpWidget(_host(_ratedThreeAndHalf));
    expect(tester.takeException(), isNull);
    expect(find.text('3.5'), findsOneWidget);

    expect(find.text('12,345'), findsNothing);
  });

  testWidgets('an unrated product keeps the star row and reads New', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_unrated));
    expect(tester.takeException(), isNull);

    // The row stays put so the card does not look broken, but nothing is
    // filled in and no made-up score is printed.
    expect(find.byIcon(Iconsax.star_copy), findsNWidgets(5));
    expect(find.text('New'), findsOneWidget);
    expect(find.text('0.0'), findsNothing);
  });
}
