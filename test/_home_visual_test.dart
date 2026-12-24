import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:file/file.dart' as fp;
import 'package:file/local.dart' as fl;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:infinity/models/product.dart';
import 'package:infinity/providers/auth_provider.dart';
import 'package:infinity/providers/cart_provider.dart';
import 'package:infinity/providers/delivery_eta_provider.dart';
import 'package:infinity/providers/edit_mode_provider.dart';
import 'package:infinity/providers/notification_provider.dart';
import 'package:infinity/providers/order_provider.dart';
import 'package:infinity/providers/product_provider.dart';
import 'package:infinity/providers/wallet_provider.dart';
import 'package:infinity/providers/wishlist_provider.dart';
import 'package:infinity/screens/home_screen.dart';
import 'package:infinity/widgets/bottom_nav.dart';
import 'package:infinity/services/supabase_service.dart';
import 'package:infinity/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LocalCache extends BaseCacheManager with ImageCacheManager {
  _LocalCache(this.files);
  final Map<String, fp.File> files;

  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) async* {
    final file = files[url];
    if (file != null) {
      yield FileInfo(
        file,
        FileSource.Cache,
        DateTime.now().add(const Duration(days: 30)),
        url,
      );
    }
  }

  @override
  Stream<FileResponse> getImageFile(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
    int? maxHeight,
    int? maxWidth,
  }) => getFileStream(
    url,
    key: key,
    headers: headers,
    withProgress: withProgress,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _items = [
  Product(
    id: 'p1',
    name: 'The Health Factory Zero Maida Whole Wheat Bread',
    description: '',
    price: 55,
    originalPrice: 65,
    category: 'Imported',
    rating: 4.4,
    unit: '350g',
    imageUrl: 'https://local/p1.webp',
    imageUrls: ['https://local/p1.webp'],
    stock: 20,
  ),
  Product(
    id: 'p2',
    name: 'Tresemme Keratin Smooth Shampoo',
    description: '',
    price: 189,
    originalPrice: 210,
    category: 'Beauty',
    rating: 4.3,
    unit: '180 ml',
    imageUrl: 'https://local/p2.webp',
    imageUrls: ['https://local/p2.webp'],
    stock: 20,
  ),
  Product(
    id: 'p3',
    name: 'Scalpe Pro Daily Anti Dandruff Shampoo',
    description: '',
    price: 190,
    originalPrice: 199,
    category: 'Pharmacy',
    rating: 4.2,
    unit: '100 ml',
    imageUrl: 'https://local/p3.jpg',
    imageUrls: ['https://local/p3.jpg'],
    stock: 20,
  ),
  Product(
    id: 'p4',
    name: 'Kurkure Masala Munch Crisps',
    description: '',
    price: 20,
    originalPrice: 21,
    category: 'Gifting',
    rating: 4.5,
    unit: '75 g',
    imageUrl: 'https://local/p4.webp',
    imageUrls: ['https://local/p4.webp'],
    stock: 20,
  ),
  Product(
    id: 'p5',
    name: 'Laptop Pro 14 Inch Thin and Light',
    description: '',
    price: 58990,
    originalPrice: 64990,
    category: 'Electronics',
    rating: 4.6,
    unit: '1 unit',
    imageUrl: 'https://local/p2.webp',
    imageUrls: ['https://local/p2.webp'],
    stock: 10,
  ),
  Product(
    id: 'p6',
    name: 'Aashirvaad Multigrain Atta',
    description: '',
    price: 299,
    originalPrice: 336,
    category: 'Decor',
    rating: 4.4,
    unit: '5 kg',
    imageUrl: 'https://local/p1.webp',
    imageUrls: ['https://local/p1.webp'],
    stock: 10,
  ),
];

class _HomeFake extends ProductProvider {
  _HomeFake() : super(autoload: false);

  @override
  List<Product> get allProducts => _items;

  @override
  List<Product> get filteredProducts => _items;

  @override
  int get productTotal => _items.length;

  @override
  List<String> get categories => const [
    'All',
    'Electronics',
    'Beauty',
    'Pharmacy',
    'Gifting',
    'Decor',
    'Kids',
    'Imported',
  ];

  @override
  List<IconData> get categoryIcons => const [Icons.grid_view];

  @override
  bool get hasMore => false;

  @override
  List<String> subCategoriesOf(String parent) => const [];

  @override
  bool inCategoryGroup(Product product, String parent) =>
      product.category == parent;

  @override
  Product? getProductById(String id) {
    for (final p in _items) {
      if (p.id == id) return p;
    }
    return null;
  }
}

Future<void> _loadFonts() async {
  final loader = FontLoader('Poppins')
    ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Poppins-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Poppins-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Poppins-Bold.ttf'));
  await loader.load();
  final iconsax = rootBundle.load(
    'packages/iconsax_flutter/fonts/FlutterIconsax.ttf',
  );
  await (FontLoader('packages/iconsax_flutter/FlutterIconsax')
        ..addFont(iconsax))
      .load();
  await (FontLoader('FlutterIconsax')
        ..addFont(
          rootBundle.load('packages/iconsax_flutter/fonts/FlutterIconsax.ttf'),
        ))
      .load();
  final materialBytes = await File(
    'C:/Users/toor/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
  ).readAsBytes();
  await (FontLoader('MaterialIcons')
        ..addFont(
          Future<ByteData>.value(
            ByteData.view(Uint8List.fromList(materialBytes).buffer),
          ),
        ))
      .load();
}

void _noop(int _) {}

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    SupabaseService.client.auth.stopAutoRefresh();
    await _loadFonts();
  });

  testWidgets('home visual', (tester) async {
    const dir = 'C:/Users/toor/AppData/Local/Temp/search_visual_imgs';
    CachedNetworkImageProvider.defaultCacheManager = _LocalCache({
      'https://local/p1.webp': fl.LocalFileSystem().file('$dir/s1.webp'),
      'https://local/p2.webp': fl.LocalFileSystem().file('$dir/s2.webp'),
      'https://local/p3.jpg': fl.LocalFileSystem().file('$dir/s3.jpg'),
      'https://local/p4.webp': fl.LocalFileSystem().file('$dir/k1.webp'),
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    final cart = CartProvider()..addToCart(_items[3]);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<ProductProvider>.value(value: _HomeFake()),
            ChangeNotifierProvider<CartProvider>.value(value: cart),
            ChangeNotifierProvider(create: (_) => AuthProvider()),
            ChangeNotifierProvider(create: (_) => DeliveryEtaProvider()),
            ChangeNotifierProvider(create: (_) => NotificationProvider()),
            ChangeNotifierProvider(create: (_) => OrderProvider()),
            ChangeNotifierProvider(create: (_) => WalletProvider()),
            ChangeNotifierProvider(create: (_) => WishlistProvider()),
            ChangeNotifierProvider(create: (_) => EditModeProvider()),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const TickerMode(
              enabled: false,
              child: Scaffold(
                body: HomeScreen(),
                bottomNavigationBar: BottomNavWidget(
                  currentIndex: 0,
                  onTap: _noop,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(() async {
      final ctx = tester.element(find.byType(HomeScreen));
      for (final url in const [
        'https://local/p1.webp',
        'https://local/p2.webp',
        'https://local/p3.jpg',
        'https://local/p4.webp',
      ]) {
        try {
          await precacheImage(
            CachedNetworkImageProvider(url, maxWidth: 900),
            ctx,
          ).timeout(const Duration(seconds: 4));
        } catch (_) {}
      }
      for (final asset in const [
        'assets/chips/all.jpg',
        'assets/chips/electronics.jpg',
        'assets/chips/beauty.jpg',
        'assets/chips/pharmacy.jpg',
        'assets/chips/gifting.jpg',
        'assets/chips/decor.jpg',
        'assets/chips/kids.jpg',
        'assets/chips/imported.jpg',
        'assets/onboarding/page_1.png',
        'assets/home/appliances.png',
        'assets/home/grocery_bag.png',
        'assets/home/tile_all.png',
        'assets/home/tile_electronics.png',
        'assets/home/tile_beauty.png',
        'assets/home/tile_pharmacy.png',
        'assets/home/tile_gifting.png',
        'assets/home/tile_decor.png',
        'assets/home/tile_kids.png',
        'assets/home/tile_imported.png',
        'assets/home/icon_all.png',
        'assets/home/icon_electronics.png',
        'assets/home/icon_beauty.png',
        'assets/home/icon_pharmacy.png',
        'assets/home/icon_gifting.png',
        'assets/home/icon_decor.png',
        'assets/home/icon_kids.png',
        'assets/home/icon_imported.png',
      ]) {
        try {
          await precacheImage(AssetImage(asset), ctx).timeout(
            const Duration(seconds: 4),
          );
        } catch (_) {}
      }
    });
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 150));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
    }
    expect(tester.takeException(), isNull);
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.4);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File(
        'C:/Users/toor/Downloads/Infinity-Multi-Commerce/screenshots/transfer_home.png',
      );
      await file.parent.create(recursive: true);
      await file.writeAsBytes(data!.buffer.asUint8List());
    });
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    SupabaseService.client.auth.stopAutoRefresh();
  });
}
