// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T09:00:00Z | Description: Automated tests for the rider run flow: pickup, code, earnings and timeline.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  test('a rider closes a run with the customer\'s code, never on a tap', () {
    final otp = read('lib/screens/delivery/delivery_otp_screen.dart');
    expect(otp, contains('DeliveryVerificationService.submit('));
    expect(otp, contains('_photo != null'));
    expect(otp, contains('if (photo == null)'));
    expect(otp, contains('Take the handover photo'));
    expect(otp, contains('Navigator.pop(context, true)'));

    final service = read('lib/services/delivery_verification_service.dart');
    expect(service, contains("rpc(\n        'complete_delivery_with_proof'"));
    expect(service, contains("from('delivery-proofs')"));
    expect(service, contains("'p_code': trimmed"));
    expect(service, contains('wrongCode'));

    final proof = read('lib/services/delivery_proof_service.dart');
    expect(proof, contains('DeliveryOtpScreen('));
    expect(proof, contains('if (verified != true) return null;'));
    expect(proof, contains("from('delivery_earnings')"));
  });

  test('pickup and handover are slides, and the run screen owns them', () {
    final run = read('lib/screens/delivery/delivery_run_screen.dart');
    expect(run, contains('SlideToConfirm('));
    expect(run, contains('Slide to mark picked up'));
    expect(run, contains('Slide to verify delivery'));
    expect(run, contains("eq('status', 'ready_for_pickup')"));
    expect(run, contains('DeliveryProofService.completeRun('));
    expect(run, contains('DeliveryTimeline.build('));

    final slide = read('lib/widgets/slide_to_confirm.dart');
    expect(slide, contains('_progress < 0.82'));
    expect(slide, contains('onHorizontalDragUpdate'));
  });

  test('the earnings screen shows what was credited on the run', () {
    final screen = read(
      'lib/screens/delivery/delivery_earnings_credited_screen.dart',
    );
    expect(screen, contains('formatRupees(receipt.credited)'));
    expect(screen, contains('DeliveryEarningsScreen()'));
    expect(screen, contains('receipt.hasCash'));

    final dashboard = read(
      'lib/screens/delivery/delivery_dashboard_screen.dart',
    );
    expect(dashboard, contains('DeliveryRunScreen(orderId: id)'));
    expect(
      dashboard,
      contains('DeliveryEarningsCreditedScreen(receipt: receipt)'),
    );

    final orders = read('lib/screens/delivery/delivery_orders_screen.dart');
    expect(orders, contains('DeliveryRunScreen(orderId: id)'));
    expect(
      orders,
      contains('DeliveryEarningsCreditedScreen(receipt: receipt)'),
    );
    expect(orders, isNot(contains('_markDelivered')));
  });

  test('every status of a run is stamped in the database', () {
    const path = 'supabase/migrations/20261220120000_order_status_events.sql';
    final sql = read(path);

    expect(
      sql,
      contains('create table if not exists public.order_status_events'),
    );
    expect(sql, contains('enable row level security'));
    expect(sql, contains('grant select on public.order_status_events'));
    expect(sql, contains('create policy order_status_events_read'));
    expect(sql, contains('o.delivery_id = (select auth.uid())'));
    expect(sql, contains('create trigger trg_log_order_status_event'));
    expect(sql, contains('update of status on public.orders'));

    final timeline = read('lib/screens/delivery/delivery_timeline_screen.dart');
    expect(timeline, contains("from('order_status_events')"));
    expect(timeline, contains('OrderStatusEvent.timesByStatus('));
    expect(timeline, contains('_eventsMissing'));
  });

  test('a first-time customer is asked where to deliver', () {
    final router = read('lib/screens/root_router.dart');
    expect(router, contains('SetDeliveryLocationScreen('));
    expect(router, contains('auth.address.trim().isEmpty'));

    final screen = read('lib/screens/set_delivery_location_screen.dart');
    expect(screen, contains('Detect my location'));
    expect(screen, contains('DeviceLocationService.current()'));
    expect(screen, contains('StoreLocationPickerScreen('));

    final cart = read('lib/screens/cart_screen.dart');
    expect(cart, contains('SelectAddressScreen('));

    final select = read('lib/screens/select_address_screen.dart');
    expect(select, contains('Address applied'));
    expect(select, contains('Confirm address'));
    expect(select, contains('AddressFormScreen()'));
  });
}
