// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T09:00:00Z | Description: Builds the rider-facing timeline for a delivery run.

/// One row of the delivery run timeline, ready to draw.
class DeliveryTimelineStep {
  final String status;
  final String label;
  final String hint;

  final bool done;
  final bool current;
  final DateTime? at;

  const DeliveryTimelineStep({
    required this.status,
    required this.label,
    required this.hint,
    required this.done,
    required this.current,
    this.at,
  });

  bool get pending => !done && !current;

  bool get cancelled => status == 'cancelled';
}

class DeliveryTimeline {
  const DeliveryTimeline._();

  /// The order statuses a rider walks through, earliest first.
  static const List<String> order = [
    'confirmed',
    'preparing',
    'ready_for_pickup',
    'out_for_delivery',
    'delivered',
  ];

  static const Map<String, String> labels = {
    'confirmed': 'Order confirmed',
    'preparing': 'Store preparing',
    'ready_for_pickup': 'Ready for pickup',
    'out_for_delivery': 'Picked up',
    'delivered': 'Delivered',
  };

  static const Map<String, String> hints = {
    'confirmed': 'The customer paid or chose cash on delivery',
    'preparing': 'The store is packing the order',
    'ready_for_pickup': 'Collect it from the store',
    'out_for_delivery': 'On the way to the customer',
    'delivered': 'Handed over with code and photo',
  };

  /// Where a status sits on the run, or -1 when it is cancelled/unknown.
  static int indexOf(String status) {
    switch (status.trim().toLowerCase()) {
      case 'pending':
      case 'confirmed':
        return 0;
      case 'preparing':
        return 1;
      case 'ready_for_pickup':
        return 2;
      case 'out_for_delivery':
        return 3;
      case 'delivered':
        return 4;
      default:
        return -1;
    }
  }

  /// The steps to draw for [status]. [events] maps a status to the moment it
  /// was reached; anything missing falls back to the stamps orders already
  /// carry, so older orders still show a truthful timeline.
  static List<DeliveryTimelineStep> build({
    required String status,
    Map<String, DateTime> events = const {},
    DateTime? createdAt,
    DateTime? deliveredAt,
  }) {
    final normalised = status.trim().toLowerCase();
    if (normalised == 'cancelled') {
      return [
        DeliveryTimelineStep(
          status: 'cancelled',
          label: 'Order cancelled',
          hint: 'This run will not be delivered',
          done: true,
          current: false,
          at: events['cancelled'] ?? createdAt,
        ),
      ];
    }

    final current = indexOf(normalised);
    final steps = <DeliveryTimelineStep>[];
    for (var i = 0; i < order.length; i++) {
      final key = order[i];
      final at = events[key] ?? _fallbackStamp(key, createdAt, deliveredAt);
      steps.add(
        DeliveryTimelineStep(
          status: key,
          label: labels[key]!,
          hint: hints[key]!,
          done: i <= current,
          current: i == current,
          at: at,
        ),
      );
    }
    return steps;
  }

  static DateTime? _fallbackStamp(
    String status,
    DateTime? createdAt,
    DateTime? deliveredAt,
  ) {
    switch (status) {
      case 'confirmed':
        return createdAt;
      case 'delivered':
        return deliveredAt;
      default:
        return null;
    }
  }

  /// `6:40 PM` for a known moment, a dash when we never recorded it.
  static String stamp(DateTime? at) {
    if (at == null) return '—';
    final local = at.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final two = hour.toString().padLeft(2, '0');
    return '$two:$minute ${local.hour < 12 ? 'AM' : 'PM'}';
  }

  /// `20 Dec 2026` for the day a run happened.
  static String day(DateTime? at) {
    if (at == null) return '—';
    final local = at.toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final month = months[local.month - 1];
    return '${local.day} $month ${local.year}';
  }

  /// How far through the run the rider is, 0 to 1.
  static double progress(String status) {
    final index = indexOf(status);
    if (index < 0) return 0;
    return (index + 1) / order.length;
  }
}
