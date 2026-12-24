// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T09:00:00Z | Description: What a rider earned and collected on one completed run.

class DeliveryRunReceipt {
  final String orderId;

  final double fee;
  final double tip;

  /// Cash on delivery money the rider is carrying for the store.
  final double cashToCollect;

  final String address;
  final DateTime at;

  /// False when the fee insert failed, so the screen can say so honestly.
  final bool feeRecorded;

  const DeliveryRunReceipt({
    required this.orderId,
    required this.fee,
    this.tip = 0,
    this.cashToCollect = 0,
    this.address = '',
    required this.at,
    this.feeRecorded = true,
  });

  double get credited => fee + tip;

  bool get hasCash => cashToCollect > 0;

  String get shortId {
    final clean = orderId.replaceAll('-', '');
    return clean.length <= 8 ? clean : clean.substring(0, 8);
  }
}
