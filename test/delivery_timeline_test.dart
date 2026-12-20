// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T09:00:00Z | Description: Automated tests for the delivery run timeline and its receipt.

import 'package:flutter_test/flutter_test.dart';

import 'package:infinity/models/delivery_run_receipt.dart';
import 'package:infinity/models/order_status_event.dart';
import 'package:infinity/utils/delivery_timeline.dart';

void main() {
  final placed = DateTime(2026, 12, 20, 18, 5);
  final delivered = DateTime(2026, 12, 20, 19, 42);

  test('an out-for-delivery run marks pickup as the current step', () {
    final steps = DeliveryTimeline.build(
      status: 'out_for_delivery',
      createdAt: placed,
    );

    expect(steps, hasLength(5));
    expect(steps.map((step) => step.status), [
      'confirmed',
      'preparing',
      'ready_for_pickup',
      'out_for_delivery',
      'delivered',
    ]);
    expect(steps.map((step) => step.done), [
      true,
      true,
      true,
      true,
      false,
    ]);
    expect(steps.where((step) => step.current).single.status, 'out_for_delivery');
    expect(steps.last.pending, isTrue);
  });

  test('a delivered run closes every step and uses the delivery stamp', () {
    final steps = DeliveryTimeline.build(
      status: 'delivered',
      createdAt: placed,
      deliveredAt: delivered,
    );

    expect(steps.every((step) => step.done), isTrue);
    expect(steps.last.current, isTrue);
    expect(steps.last.at, delivered);
    expect(steps.first.at, placed);
  });

  test('recorded status events beat the fallback stamps', () {
    final readyAt = DateTime(2026, 12, 20, 18, 40);
    final steps = DeliveryTimeline.build(
      status: 'ready_for_pickup',
      createdAt: placed,
      events: {'ready_for_pickup': readyAt},
    );

    final ready = steps.firstWhere(
      (step) => step.status == 'ready_for_pickup',
    );
    expect(ready.at, readyAt);
    expect(ready.current, isTrue);
    expect(
      steps.firstWhere((step) => step.status == 'preparing').at,
      isNull,
    );
  });

  test('a cancelled run is one honest row, not a fake journey', () {
    final steps = DeliveryTimeline.build(status: 'CANCELLED', createdAt: placed);

    expect(steps, hasLength(1));
    expect(steps.single.cancelled, isTrue);
    expect(steps.single.label, 'Order cancelled');
    expect(steps.single.done, isTrue);
    expect(steps.single.at, placed);
  });

  test('a pending order sits on the first step, not on a fake one', () {
    final steps = DeliveryTimeline.build(status: 'pending', createdAt: placed);

    expect(steps.first.current, isTrue);
    expect(steps.skip(1).every((step) => step.pending), isTrue);
    expect(DeliveryTimeline.indexOf('nonsense'), -1);
    expect(DeliveryTimeline.progress('nonsense'), 0);
  });

  test('progress grows with every step of the run', () {
    expect(DeliveryTimeline.progress('confirmed'), 0.2);
    expect(DeliveryTimeline.progress('ready_for_pickup'), 0.6);
    expect(DeliveryTimeline.progress('delivered'), 1);
  });

  test('times read the way a rider says them', () {
    expect(DeliveryTimeline.stamp(DateTime(2026, 12, 20, 18, 5)), '06:05 PM');
    expect(DeliveryTimeline.stamp(DateTime(2026, 12, 20, 0, 7)), '12:07 AM');
    expect(DeliveryTimeline.stamp(null), '—');
    expect(DeliveryTimeline.day(DateTime(2026, 12, 20, 18, 5)), '20 Dec 2026');
    expect(DeliveryTimeline.day(null), '—');
  });

  test('the first time a status was reached is the one kept', () {
    final first = DateTime(2026, 12, 20, 18, 5);
    final again = DateTime(2026, 12, 20, 18, 9);
    final times = OrderStatusEvent.timesByStatus([
      OrderStatusEvent(status: 'confirmed', at: placed),
      OrderStatusEvent(status: 'confirmed', at: first),
      OrderStatusEvent(status: 'CONFIRMED', at: again),
      OrderStatusEvent(status: 'preparing', at: null),
      const OrderStatusEvent(status: ''),
    ]);

    expect(times['confirmed'], first);
    expect(times['preparing'], isNull);
    expect(times.containsKey(''), isFalse);
  });

  test('a receipt adds the fee and the tip, and knows about cash', () {
    final receipt = DeliveryRunReceipt(
      orderId: 'a1b2c3d4-e5f6-0000-0000-000000000000',
      fee: 35,
      tip: 20,
      cashToCollect: 480,
      at: delivered,
    );

    expect(receipt.credited, 55);
    expect(receipt.hasCash, isTrue);
    expect(receipt.shortId, 'a1b2c3d4');
    expect(receipt.feeRecorded, isTrue);
  });
}
