// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for main.

import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:infinity/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../providers/cart_provider.dart';
import '../providers/delivery_eta_provider.dart';
import '../providers/product_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/edit_mode_provider.dart';
import '../providers/order_provider.dart';
import '../providers/wishlist_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/wallet_provider.dart';
import '../services/analytics.dart';
import '../services/backend/backend_config.dart';
import '../services/deep_link_service.dart';
import '../services/error_reporter.dart';
import '../services/push_service.dart';
import '../services/system_bars_service.dart';
import '../screens/splash_screen.dart';
import '../widgets/night_sky.dart';
import '../widgets/app_lifecycle_recovery.dart';
import '../utils/app_fonts.dart';
import '../theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (BackendConfig.useFirestore) {
    // Android reads the configuration from google-services.json, which push
    // already depends on, so no generated options file is needed.
    await Firebase.initializeApp();
  }
  ErrorReporter.start();
  Analytics.start();
  await AppFonts.prepare();
  await NightSky.load();
  PushService.navigatorKey = GlobalKey<NavigatorState>();
  unawaited(PushService.start());
  await SystemChrome.setEnabledSystemUIMode(
    SystemUiMode.manual,
    overlays: SystemUiOverlay.values,
  );
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
    ),
  );
  runApp(const MyApp());
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    try {
      await DeepLinkService.start();
    } catch (error, stack) {
      await ErrorReporter.report(error, stack, source: 'deep_link_start');
    }
    DeepLinkService.markAppReady();
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => ProductProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => OrderProvider()),
        ChangeNotifierProvider(create: (_) => WishlistProvider()),
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
        ChangeNotifierProvider(create: (_) => EditModeProvider()),
        ChangeNotifierProxyProvider2<
          AuthProvider,
          ProductProvider,
          DeliveryEtaProvider
        >(
          create: (_) => DeliveryEtaProvider(),
          update: (_, auth, products, eta) {
            if (eta == null) return DeliveryEtaProvider();
            return eta..setInputs(
              lat: auth.deliveryLat,
              lng: auth.deliveryLng,
              sellersWithProducts: {
                for (final p in products.allProducts) p.sellerId,
              },
            );
          },
        ),
      ],
      child: MaterialApp(
        navigatorKey: PushService.navigatorKey,
        title: 'Infinity - Quick Store',
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.light,
        theme: buildAppTheme(),
        builder: (context, child) {
          if (child == null) return const SizedBox.shrink();
          SystemBars.apply();
          final strip = MediaQuery.of(context).viewInsets.bottom > 0
              ? 0.0
              : MediaQuery.of(context).viewPadding.bottom;
          return AppLifecycleRecovery(
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: const SystemUiOverlayStyle(
                systemNavigationBarColor: Colors.white,
                systemNavigationBarIconBrightness: Brightness.dark,
                systemNavigationBarDividerColor: Colors.transparent,
                systemNavigationBarContrastEnforced: false,
              ),
              child: Stack(
                children: [
                  Positioned.fill(child: child),
                  if (strip > 0)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: strip,
                      child: ColoredBox(color: Colors.white),
                    ),
                ],
              ),
            ),
          );
        },
        home: const SplashScreen(),
      ),
    );
  }
}
