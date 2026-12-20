// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for delivery pricing.

library;

class DeliveryPricing {
  const DeliveryPricing({
    this.freeThreshold = defaultFreeThreshold,
    this.baseFee = defaultBaseFee,
    this.perStore = true,
  });

  static const double defaultFreeThreshold = 299;
  static const double defaultBaseFee = 29;

  static const keyFreeThreshold = 'delivery.free_threshold';
  static const keyBaseFee = 'delivery.base_fee';
  static const keyPerStore = 'delivery.charge_per_store';

  static const keys = [keyFreeThreshold, keyBaseFee, keyPerStore];

  final double freeThreshold;
  final double baseFee;

  final bool perStore;

  static const defaults = DeliveryPricing();

  factory DeliveryPricing.fromConfigRows(Iterable<Map<String, dynamic>> rows) {
    var threshold = defaultFreeThreshold;
    var fee = defaultBaseFee;
    var perStore = true;
    for (final row in rows) {
      final key = row['key'];
      final number =
          (row['numeric_value'] as num?)?.toDouble() ??
          double.tryParse('${row['value'] ?? ''}');
      switch (key) {
        case keyFreeThreshold:
          if (number != null && number >= 0) threshold = number;
        case keyBaseFee:
          if (number != null && number >= 0) fee = number;
        case keyPerStore:
          final raw = '${row['value'] ?? ''}'.trim().toLowerCase();
          if (raw == 'true' || raw == 'false') perStore = raw == 'true';
      }
    }
    return DeliveryPricing(
      freeThreshold: threshold,
      baseFee: fee,
      perStore: perStore,
    );
  }

  double feeForSubtotal(double subtotal) =>
      subtotal > 0 && subtotal < freeThreshold ? baseFee : 0;

  double feeForSellerSubtotals(Iterable<double> sellerSubtotals) {
    if (perStore) {
      var fee = 0.0;
      for (final subtotal in sellerSubtotals) {
        fee += feeForSubtotal(subtotal);
      }
      return fee;
    }
    var total = 0.0;
    for (final subtotal in sellerSubtotals) {
      total += subtotal;
    }
    return feeForSubtotal(total);
  }
}
