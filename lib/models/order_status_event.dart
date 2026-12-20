// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T09:00:00Z | Description: One movement of an order between statuses.

class OrderStatusEvent {
  final String status;
  final DateTime? at;
  final String? actorId;

  const OrderStatusEvent({required this.status, this.at, this.actorId});

  factory OrderStatusEvent.fromRow(Map<String, dynamic> row) {
    return OrderStatusEvent(
      status: (row['status'] as String? ?? '').trim().toLowerCase(),
      at: DateTime.tryParse(row['created_at'] as String? ?? ''),
      actorId: row['actor_id'] as String?,
    );
  }

  /// The first moment each status was reached, keyed by status.
  static Map<String, DateTime> timesByStatus(
    Iterable<OrderStatusEvent> events,
  ) {
    final out = <String, DateTime>{};
    for (final event in events) {
      final at = event.at;
      final status = event.status.trim().toLowerCase();
      if (at == null || status.isEmpty) continue;
      final seen = out[status];
      if (seen == null || at.isBefore(seen)) out[status] = at;
    }
    return out;
  }
}
