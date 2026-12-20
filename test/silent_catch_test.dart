// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Automated tests for silent catch test.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  test('there is one shared one-line notice for action failures', () {
    final common = read('lib/widgets/role_common.dart');
    expect(common, contains('void roleSay(BuildContext context'));
    expect(common, contains('hideCurrentSnackBar()'));
  });

  test('payment methods say when a write fails', () {
    final src = read('lib/screens/payment_methods_screen.dart');
    expect(src, contains('paymentMethodsSetDefaultFailed'));
    expect(src, contains('paymentMethodsDeleteFailed'));
    expect(src, contains('roleSay('));
    final arb = read('lib/l10n/app_en.arb');
    expect(arb, contains("Couldn't set this as your default"));
    expect(arb, contains("Couldn't remove this payment method"));
  });

  test('claiming a run can lose the race, loudly', () {
    final src = read('lib/screens/delivery/delivery_orders_screen.dart');

    expect(src, contains(".select('id')"));

    expect(src, contains('deliveryOrdersClaimLost'));
    expect(src, contains('deliveryOrdersAcceptFailed'));
    final arb = read('lib/l10n/app_en.arb');
    expect(arb, contains('taken by another partner'));
    expect(arb, contains("Couldn't accept this order"));
  });

  test('marking delivered splits the order write from the earnings write', () {
    // The server closes the run; the fee is written afterwards, on its own,
    // so a failed fee insert never hides a successful delivery.
    final proof = read('lib/services/delivery_proof_service.dart');
    expect(proof, contains('DeliveryOtpScreen('));
    expect(proof, contains('if (verified != true) return null;'));
    expect(proof, contains('feeRecorded'));
    expect(proof, contains("from('delivery_earnings')"));
    expect(proof, contains('Delivery fee not recorded'));

    final verify = read('lib/services/delivery_verification_service.dart');
    expect(verify, contains("rpc("));
    expect(verify, contains('complete_delivery_with_proof'));
    expect(verify, isNot(contains('delivery_earnings')));

    final otp = read('lib/screens/delivery/delivery_otp_screen.dart');
    expect(otp, contains('Could not complete the delivery'));
    expect(otp, contains('That code does not match'));

    final arb = read('lib/l10n/app_en.arb');
    expect(arb, contains('delivery fee could not be recorded'));
    expect(arb, contains('tell the admin'));
  });

  test('the online switch reverts and explains when the server refuses', () {
    final auth = read('lib/providers/auth_provider.dart');
    expect(auth, contains('Future<bool> setOnlineStatus'));
    expect(auth, contains('_isOnline = !online;'));
    final dash = read('lib/screens/delivery/delivery_dashboard_screen.dart');
    expect(dash, contains('roleSay('));
    expect(dash, contains('deliveryDashOnlineToggleFailed'));
    expect(
      read('lib/l10n/app_en.arb'),
      contains("Couldn't update your online status"),
    );
  });

  test('a failed profile load is stale, retried, and shown', () {
    final auth = read('lib/providers/auth_provider.dart');
    expect(auth, contains('bool _profileStale = false;'));
    expect(auth, contains('bool get profileStale => _profileStale;'));
    expect(auth, contains('refreshProfile'));
    expect(auth, contains('Duration(seconds: 2)'));
    expect(auth, contains('Duration(seconds: 6)'));
    expect(auth, contains('Duration(seconds: 15)'));

    final profile = read('lib/screens/profile_screen.dart');
    expect(profile, contains('authProvider.profileStale'));
    expect(profile, contains('RoleInlineError('));

    expect(profile, contains('l10n.profileStale'));
    expect(
      read('lib/l10n/app_en.arb'),
      contains("Couldn't load your account details."),
    );

    expect(auth, contains('_profileStale = false;'));
  });

  test('a cart that could not sync says so and can resend', () {
    final provider = read('lib/providers/cart_provider.dart');

    expect(provider, contains('bool syncFailedInternal = false;'));
    expect(provider, contains('bool get syncFailed => syncFailedInternal;'));
    expect(provider, contains('retrySync'));

    final screen = read('lib/screens/cart_screen.dart');
    expect(screen, contains('cartProvider.syncFailed'));
    expect(screen, contains('l10n.cartSyncFailed'));
    expect(screen, contains('l10n.cartSyncRetry'));

    final arb = read('lib/l10n/app_en.arb');
    expect(arb, contains('cartSyncFailed'));
    expect(arb, contains('cartSyncRetry'));
  });

  test('product requests say when the list could not load', () {
    final src = read('lib/screens/help_screens.dart');
    expect(src, contains('bool _loadFailed = false;'));
    expect(src, contains('RoleInlineError('));

    expect(src, contains('l10n.helpRequestsLoadFailed'));
    expect(
      read('lib/l10n/app_en.arb'),
      contains("Couldn't load your requests."),
    );
  });

  test('no empty catch blocks remain anywhere in the app', () {
    final emptyCatch = RegExp(r'catch\s*\([^)]*\)\s*\{\s*\}');
    final offenders = <String>[];
    for (final file
        in Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))) {
      final source = file.readAsStringSync();
      for (final match in emptyCatch.allMatches(source)) {
        final line = '\n'.allMatches(source.substring(0, match.start)).length;
        offenders.add('${file.path}:${line + 1}');
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'every catch must handle its failure — found: '
          '${offenders.join(', ')}',
    );
  });
}
