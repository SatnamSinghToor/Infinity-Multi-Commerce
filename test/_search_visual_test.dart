import 'dart:convert';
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
import 'package:infinity/providers/edit_mode_provider.dart';
import 'package:infinity/providers/product_provider.dart';
import 'package:infinity/providers/wishlist_provider.dart';
import 'package:infinity/screens/search_screen.dart';
import 'package:infinity/services/supabase_service.dart';
import 'package:infinity/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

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

class _Fake extends ProductProvider {
  _Fake(this.items) : super(autoload: false);
  final List<Product> items;

  @override
  Map<String, String> get categoryIds => const {'Hair': 'cat-hair'};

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
  }) async => ProductPage(page == 1 ? items : const [], items.length);
}

const _shampooImages = [
  'https://local/s1.webp',
  'https://local/s2.webp',
  'https://local/s3.jpg',
  'https://local/s1.webp',
];
const _s2Images = [
  'https://local/s2.webp',
  'https://local/s1.webp',
  'https://local/s3.jpg',
  'https://local/s2.webp',
];
const _s3Images = [
  'https://local/s3.jpg',
  'https://local/s1.webp',
  'https://local/s2.webp',
  'https://local/s3.jpg',
];
const _kImages = [
  'https://local/k1.webp',
  'https://local/k2.webp',
  'https://local/k3.webp',
  'https://local/k1.webp',
];

const _items = [
  Product(
    id: 's1',
    name: "L'Oreal Paris Hyaluron Pure 72H Purifying Shampoo",
    description: '',
    price: 196,
    originalPrice: 230,
    category: 'Hair',
    rating: 4.4,
    unit: '200 ml',
    imageUrl: 'https://local/s1.webp',
    imageUrls: _shampooImages,
    stock: 20,
    highlights: ['Hyaluronic Acid', 'Scalp Irritation'],
  ),
  Product(
    id: 's2',
    name: 'Tresemme Keratin Smooth Shampoo',
    description: '',
    price: 189,
    originalPrice: 189,
    category: 'Hair',
    rating: 4.3,
    unit: '180 ml',
    imageUrl: 'https://local/s2.webp',
    imageUrls: _s2Images,
    stock: 20,
    highlights: ['Frizzy Hair', 'Keratin Protein'],
  ),
  Product(
    id: 's3',
    name: 'Scalpe Pro Daily Anti Dandruff Shampoo',
    description: '',
    price: 190,
    originalPrice: 199,
    category: 'Hair',
    rating: 4.2,
    unit: '100 ml',
    imageUrl: 'https://local/s3.jpg',
    imageUrls: _s3Images,
    stock: 20,
    highlights: ['Dandruff', 'Paraben Free', 'Piroctone Olamine'],
  ),
  Product(
    id: 'k1',
    name: 'Kurkure Masala Munch Crisps',
    description: '',
    price: 20,
    originalPrice: 20,
    category: 'Chips & Namkeen',
    rating: 4.5,
    unit: '75 g',
    imageUrl: 'https://local/k1.webp',
    imageUrls: _kImages,
    stock: 20,
    brand: 'Kurkure',
    highlights: ['Party Snack'],
  ),
  Product(
    id: 'k2',
    name: 'Kurkure Puffcorn Yummy Cheese',
    description: '',
    price: 20,
    originalPrice: 20,
    category: 'Chips & Namkeen',
    rating: 4.4,
    unit: '58 g',
    imageUrl: 'https://local/k2.webp',
    imageUrls: _kImages,
    stock: 20,
    brand: 'Kurkure',
  ),
  Product(
    id: 'k3',
    name: 'Kurkure Chilli Chatka Masala Crisps',
    description: '',
    price: 20,
    originalPrice: 20,
    category: 'Chips & Namkeen',
    rating: 4.3,
    unit: '78.9 g',
    imageUrl: 'https://local/k3.webp',
    imageUrls: _kImages,
    stock: 20,
    brand: 'Kurkure',
  ),
];

/// A 16x16 grey PNG: the preview only needs *an* image it can decode, not a
/// photo, so the test never touches the network or somebody's cache folder.
const String _samplePng =
    'iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAYAAAAf8/9hAAAAGklEQVR42mO4dOnSf0ow'
    'w6gBowaMGjBcDAAA0dt1LjnB4YEAAAAASUVORK5CYII=';

/// The SDK's Material icon font, when this machine has it. Widget tests do not
/// load it and the path differs per machine, so it is optional: without it the
/// icons render as boxes, and nothing fails.
Future<ByteData>? _materialIconFont() {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return null;
  for (final name in const [
    'MaterialIcons-Regular.otf',
    'materialicons-regular.otf',
  ]) {
    final file = File('$root/bin/cache/artifacts/material_fonts/$name');
    if (file.existsSync()) {
      return file.readAsBytes().then(
        (bytes) => ByteData.view(Uint8List.fromList(bytes).buffer),
      );
    }
  }
  return null;
}

void main() {
  testWidgets('render search result screenshot', (tester) async {
    final loader = FontLoader('Poppins')
      ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Poppins-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Poppins-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Poppins-Bold.ttf'));
    await loader.load();
    await tester.runAsync(() async {
      final iconFont = rootBundle.load(
        'packages/iconsax_flutter/fonts/FlutterIconsax.ttf',
      );
      await (FontLoader('packages/iconsax_flutter/FlutterIconsax')
            ..addFont(iconFont))
          .load();
      await (FontLoader('FlutterIconsax')
            ..addFont(
              rootBundle.load(
                'packages/iconsax_flutter/fonts/FlutterIconsax.ttf',
              ),
            ))
          .load();
      final material = _materialIconFont();
      if (material != null) {
        await (FontLoader('MaterialIcons')..addFont(material)).load();
      }
    });
    GoogleFonts.config.allowRuntimeFetching = false;

    final dir = Directory('${Directory.systemTemp.path}/search_visual_imgs')
      ..createSync(recursive: true);
    final sample = File('${dir.path}/sample.png')
      ..writeAsBytesSync(base64Decode(_samplePng));
    CachedNetworkImageProvider.defaultCacheManager = _LocalCache({
      for (final url in const [
        'https://local/s1.webp',
        'https://local/s2.webp',
        'https://local/s3.jpg',
        'https://local/k1.webp',
        'https://local/k2.webp',
        'https://local/k3.webp',
      ])
        url: fl.LocalFileSystem().file(sample.path),
    });

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final cart = CartProvider()
      ..addToCart(_items[0])
      ..addToCart(_items[3]);
    SupabaseService.client.auth.stopAutoRefresh();
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<ProductProvider>.value(
              value: _Fake(_items),
            ),
            ChangeNotifierProvider<CartProvider>.value(value: cart),
            ChangeNotifierProvider(create: (_) => WishlistProvider()),
            ChangeNotifierProvider(create: (_) => EditModeProvider()),
            ChangeNotifierProvider(create: (_) => AuthProvider()),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const TickerMode(
              enabled: false,
              child: SearchScreen(initialTerms: ['shampoo', 'kurkure']),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(() async {
      final ctx = tester.element(find.byType(SearchScreen));
      for (final url in const [
        'https://local/s1.webp',
        'https://local/s2.webp',
        'https://local/s3.jpg',
        'https://local/k1.webp',
      ]) {
        await precacheImage(
          CachedNetworkImageProvider(url, maxWidth: 900),
          ctx,
        ).timeout(const Duration(seconds: 5));
      }
    });
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(tester.takeException(), isNull);
    SupabaseService.client.auth.stopAutoRefresh();

    final outPath =
        '${Directory.systemTemp.path}/search_result_preview.png';
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File(outPath);
      await file.parent.create(recursive: true);
      await file.writeAsBytes(data!.buffer.asUint8List());
    });
  });
}
