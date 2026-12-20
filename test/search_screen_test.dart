// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T00:00:00Z | Description: Automated widget tests for the search results shelves.

import 'package:material_ui/material_ui.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:infinity/models/product.dart';
import 'package:infinity/providers/auth_provider.dart';
import 'package:infinity/providers/cart_provider.dart';
import 'package:infinity/providers/edit_mode_provider.dart';
import 'package:infinity/providers/product_provider.dart';
import 'package:infinity/providers/wishlist_provider.dart';
import 'package:infinity/screens/search_listing_screen.dart';
import 'package:infinity/screens/search_screen.dart';
import 'package:infinity/services/supabase_service.dart';
import 'package:infinity/widgets/product_card.dart';

class _SearchCall {
  final String query;
  final String? categoryId;
  final String? categoryName;
  final String? brand;
  final int page;

  const _SearchCall({
    required this.query,
    required this.page,
    this.categoryId,
    this.categoryName,
    this.brand,
  });
}

class _FakeProductProvider extends ProductProvider {
  _FakeProductProvider(this.products) : super(autoload: false);

  final List<Product> products;
  final List<_SearchCall> calls = [];

  @override
  Map<String, String> get categoryIds => const {
    'Hair': 'cat-hair',
    'Chips & Namkeen': 'cat-chips',
    'Snacks': 'cat-snacks',
  };

  @override
  Future<ProductPage> searchProducts(
    String query, {
    String? categoryName,
    String? subCategory,
    String? categoryId,
    String? brand,
    bool offersOnly = false,
    bool inStockOnly = false,
    String sort = 'relevance',
    int page = 1,
    int pageSize = ProductProvider.pageSize,
  }) async {
    calls.add(
      _SearchCall(
        query: query,
        page: page,
        categoryId: categoryId,
        categoryName: categoryName,
        brand: brand,
      ),
    );
    if (page > 1) return ProductPage(const [], products.length);
    return ProductPage(products, products.length);
  }
}

const _shampooA = Product(
  id: 's1',
  name: 'Pilgrim Spanish Rosemary Shampoo',
  description: '',
  price: 196,
  originalPrice: 230,
  category: 'Hair',
  rating: 4.4,
  unit: '200 ml',
  stock: 20,
  highlights: ['Hyaluronic Acid', 'Scalp Care'],
);

const _shampooB = Product(
  id: 's2',
  name: 'Clinic Plus Shampoo',
  description: '',
  price: 189,
  originalPrice: 189,
  category: 'Hair',
  rating: 4.1,
  unit: '180 ml',
  stock: 20,
);

const _kurkure = Product(
  id: 'k1',
  name: 'Kurkure Masala Munch',
  description: '',
  price: 20,
  originalPrice: 20,
  category: 'Chips & Namkeen',
  rating: 4.2,
  unit: '75 g',
  stock: 20,
  brand: 'Kurkure',
);

const _lays = Product(
  id: 'l1',
  name: "Lay's Chips",
  description: '',
  price: 20,
  originalPrice: 20,
  category: 'Snacks',
  rating: 4.0,
  unit: '50 g',
  stock: 20,
  brand: "Lay's",
);

Widget _host({
  required _FakeProductProvider provider,
  required CartProvider cart,
  required List<String> terms,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<ProductProvider>.value(value: provider),
      ChangeNotifierProvider<CartProvider>.value(value: cart),
      ChangeNotifierProvider(create: (_) => WishlistProvider()),
      ChangeNotifierProvider(create: (_) => EditModeProvider()),
      ChangeNotifierProvider(create: (_) => AuthProvider()),
    ],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: TickerMode(
        enabled: false,
        child: SearchScreen(initialTerms: terms),
      ),
    ),
  );
}

Future<CartProvider> _pumpSearch(
  WidgetTester tester, {
  required _FakeProductProvider provider,
  List<String> terms = const ['shampoo'],
  CartProvider? cart,
}) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final cartProvider = cart ?? CartProvider();
  await tester.pumpWidget(
    _host(provider: provider, cart: cartProvider, terms: terms),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 20));
  await tester.pump();
  SupabaseService.client.auth.stopAutoRefresh();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 120));
  // Let any engine font-change message arrive, then drain its frame callback.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  await tester.pump();
  return cartProvider;
}

void main() {
  setUpAll(() => SupabaseService.client);
  tearDown(() => SupabaseService.client.auth.stopAutoRefresh());

  testWidgets('results render as horizontal shelves with see-all rows', (
    tester,
  ) async {
    final provider = _FakeProductProvider(const [_shampooA, _shampooB]);
    await _pumpSearch(tester, provider: provider);

    expect(tester.takeException(), isNull);
    expect(find.text('Shampoo'), findsOneWidget);
    expect(find.text('Pilgrim Spanish Rosemary Shampoo'), findsOneWidget);
    expect(find.text('Clinic Plus Shampoo'), findsOneWidget);
    expect(find.text('See all Shampoo'), findsOneWidget);
    expect(find.text('₹98/100 ml'), findsOneWidget);
    expect(find.text('Hyaluronic Acid'), findsOneWidget);
    expect(find.byType(ProductCard), findsNWidgets(2));
  });

  testWidgets('matching brand gets its own shelf ahead of a category shelf', (
    tester,
  ) async {
    final provider = _FakeProductProvider(const [_kurkure, _lays]);
    await _pumpSearch(tester, provider: provider, terms: const ['kurkure']);

    expect(tester.takeException(), isNull);
    expect(find.text('Kurkure'), findsOneWidget);
    expect(find.text('See all Kurkure'), findsOneWidget);
    expect(find.text('See all Snacks'), findsOneWidget);
    expect(find.text('Kurkure Masala Munch'), findsOneWidget);
    expect(find.text("Lay's Chips"), findsOneWidget);
  });

  testWidgets('adding a product brings up the floating view cart bar', (
    tester,
  ) async {
    final provider = _FakeProductProvider(const [_shampooA, _shampooB]);
    final cart = await _pumpSearch(tester, provider: provider);

    expect(find.text('View cart'), findsNothing);
    await tester.tap(find.byKey(ProductCard.addKey).first);
    await tester.pump();

    expect(cart.itemCount, 1);
    expect(find.text('View cart'), findsOneWidget);
    expect(find.text('1 item'), findsOneWidget);
    expect(find.byKey(ProductCard.stepperKey), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('see all opens the full search listing for that shelf', (
    tester,
  ) async {
    final provider = _FakeProductProvider(const [_shampooA, _shampooB]);
    await _pumpSearch(tester, provider: provider);

    await tester.tap(find.text('See all Shampoo'));
    await tester.pumpAndSettle();

    expect(find.byType(SearchListingScreen), findsOneWidget);
    final call = provider.calls.last;
    expect(call.query, 'shampoo');
    expect(call.categoryId, 'cat-hair');
    expect(call.categoryName, 'Hair');
    expect(call.brand, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('see all on a brand shelf filters the listing by brand', (
    tester,
  ) async {
    final provider = _FakeProductProvider(const [_kurkure, _lays]);
    await _pumpSearch(tester, provider: provider, terms: const ['kurkure']);

    await tester.tap(find.text('See all Kurkure'));
    await tester.pumpAndSettle();

    expect(find.byType(SearchListingScreen), findsOneWidget);
    final call = provider.calls.last;
    expect(call.query, 'kurkure');
    expect(call.brand, 'Kurkure');
    expect(call.categoryId, 'cat-chips');
    expect(tester.takeException(), isNull);
  });

  testWidgets('typing a new query runs a fresh search after the debounce', (
    tester,
  ) async {
    final provider = _FakeProductProvider(const [_shampooA]);
    await _pumpSearch(tester, provider: provider);
    expect(provider.calls, hasLength(1));

    await tester.enterText(find.byType(TextField), 'kurkure');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(provider.calls, hasLength(2));
    expect(provider.calls.last.query, 'kurkure');
    expect(provider.calls.last.page, 1);
  });
}
