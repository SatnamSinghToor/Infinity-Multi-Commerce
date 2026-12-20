// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for app lifecycle recovery.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase/supabase.dart';

import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/order_provider.dart';
import '../providers/product_provider.dart';
import '../providers/wallet_provider.dart';
import '../providers/wishlist_provider.dart';
import '../services/supabase_service.dart';

class AppLifecycleRecovery extends StatefulWidget {
  final Widget child;

  const AppLifecycleRecovery({super.key, required this.child});

  @override
  State<AppLifecycleRecovery> createState() => _AppLifecycleRecoveryState();
}

class _AppLifecycleRecoveryState extends State<AppLifecycleRecovery>
    with WidgetsBindingObserver {
  static const _refreshAfter = Duration(seconds: 15);
  static const _networkTimeout = Duration(seconds: 12);

  DateTime? _backgroundedAt;
  bool _recovering = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _backgroundedAt ??= DateTime.now();

      SupabaseService.client.auth.stopAutoRefresh();
      return;
    }

    if (state != AppLifecycleState.resumed) return;
    final pausedAt = _backgroundedAt;
    _backgroundedAt = null;
    if (pausedAt == null) return;
    if (DateTime.now().difference(pausedAt) < _refreshAfter) {
      SupabaseService.client.auth.startAutoRefresh();
      return;
    }
    unawaited(_recoverAfterPause());
  }

  Future<void> _recoverAfterPause() async {
    if (_recovering) return;
    _recovering = true;
    final client = SupabaseService.client;

    try {
      final session = client.auth.currentSession;
      final expiresAt = session?.expiresAt;
      final expiresSoon =
          expiresAt != null &&
          DateTime.fromMillisecondsSinceEpoch(expiresAt * 1000)
                  .difference(DateTime.now()) <=
              const Duration(minutes: 2);
      if (session != null && (session.isExpired || expiresSoon)) {
        try {
          await client.auth.refreshSession().timeout(_networkTimeout);
        } on AuthRetryableFetchException catch (error) {
          debugPrint('Resume session refresh deferred: $error');
        } on AuthException catch (error) {
          debugPrint('Resume session lost: $error');
          if (mounted) await context.read<AuthProvider>().signOut();
          return;
        } catch (error) {
          debugPrint('Resume session refresh deferred: $error');
        }
      }

      client.auth.startAutoRefresh();

      if (!mounted) return;

      unawaited(context.read<ProductProvider>().reload());

      if (context.read<AuthProvider>().isLoggedIn) {
        unawaited(context.read<CartProvider>().loadCart());
        unawaited(context.read<WishlistProvider>().loadWishlist());
        final orders = context.read<OrderProvider>();
        unawaited(orders.loadOrders());

        orders.rewatchAllStatuses();
        final notifications = context.read<NotificationProvider>();
        unawaited(notifications.loadNotifications());
        notifications.rewatchLive();
        unawaited(context.read<WalletProvider>().loadTransactions());
      }
    } catch (error, stackTrace) {
      debugPrint('App resume recovery failed: $error\n$stackTrace');
    } finally {
      _recovering = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
