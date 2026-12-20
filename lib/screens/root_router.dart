// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for root router.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/order_provider.dart';
import '../providers/wallet_provider.dart';
import '../providers/wishlist_provider.dart';
import '../services/push_service.dart';
import '../utils/constants.dart';
import 'auth/login_screen.dart';
import 'main_shell.dart';
import 'onboarding_screen.dart';
import 'set_delivery_location_screen.dart';
import 'seller/seller_dashboard_screen.dart';
import 'delivery/delivery_dashboard_screen.dart';
import 'admin/admin_dashboard_screen.dart';

class RootRouter extends StatefulWidget {
  const RootRouter({super.key});

  @override
  State<RootRouter> createState() => _RootRouterState();
}

class _RootRouterState extends State<RootRouter> {
  String? _syncedUserId;

  bool? _onboardingSeen;

  /// The customer has picked a delivery pin this session (or skipped it).
  bool _locationChosen = false;

  @override
  void initState() {
    super.initState();
    OnboardingScreen.hasSeen().then((seen) {
      if (mounted) setState(() => _onboardingSeen = seen);
    });

    PushService.onPush = () {
      if (mounted) context.read<NotificationProvider>().loadNotifications();
    };
  }

  void _onOnboardingFinished(bool createAccount) {
    setState(() => _onboardingSeen = true);
  }

  void _onOnboardingSkipped() {
    setState(() => _onboardingSeen = true);
    context.read<AuthProvider>().continueAsGuest();
  }

  void _forgetSignedOutUserData() {
    _syncedUserId = null;
    _locationChosen = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CartProvider>().resetLocal();
      context.read<WishlistProvider>().resetLocal();
      context.read<OrderProvider>().resetLocal();
      context.read<NotificationProvider>().resetLocal();
      context.read<WalletProvider>().resetLocal();
    });
  }

  void _syncUserData(AuthProvider auth) {
    if (!auth.isLoggedIn) {
      _syncedUserId = null;
      return;
    }
    if (_syncedUserId == auth.userId) return;
    _syncedUserId = auth.userId;
    context.read<CartProvider>().loadCart();
    context.read<WishlistProvider>().loadWishlist();

    unawaited(OrderProvider.loadPricing());

    unawaited(PushService.askPermission());
    context.read<OrderProvider>()
      ..loadOrders()
      ..watchAllStatuses();
    context.read<NotificationProvider>()
      ..loadNotifications()
      ..watchLive();
    context.read<WalletProvider>().loadTransactions();
  }

  @override
  Widget build(BuildContext context) {
    final screen = _screen(context);

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 380),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.98, end: 1).animate(animation),
          child: child,
        ),
      ),
      child: KeyedSubtree(key: ValueKey(screen.runtimeType), child: screen),
    );
  }

  Widget _screen(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (!auth.initialized) {
      return const Scaffold(
        backgroundColor: AppConstants.backgroundColor,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (!auth.isLoggedIn) {
      if (_syncedUserId != null) _forgetSignedOutUserData();

      if (auth.isGuest) return const MainShell();

      if (_onboardingSeen == null) {
        return const Scaffold(
          backgroundColor: AppConstants.backgroundColor,
          body: Center(child: CircularProgressIndicator()),
        );
      }
      if (_onboardingSeen == false) {
        return OnboardingScreen(
          onFinished: _onOnboardingFinished,
          onSkip: _onOnboardingSkipped,
        );
      }
      return const LoginScreen();
    }

    _syncUserData(auth);

    switch (auth.role) {
      case UserRole.seller:
        return const SellerDashboardScreen();
      case UserRole.delivery:
        return const DeliveryDashboardScreen();
      case UserRole.admin:
        return const AdminDashboardScreen();
      case UserRole.customer:
        if (!_locationChosen && auth.address.trim().isEmpty) {
          return SetDeliveryLocationScreen(
            onDone: () => setState(() => _locationChosen = true),
          );
        }
        return const MainShell();
    }
  }
}
