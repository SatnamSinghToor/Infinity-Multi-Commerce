// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for checkout math.

library;

double couponDiscountFor(Map<String, dynamic>? coupon, double subtotal) {
  if (coupon == null) return 0;
  final percent = (coupon['discount_percent'] as num?)?.toDouble() ?? 0;
  final maxDiscount =
      (coupon['max_discount'] as num?)?.toDouble() ?? double.infinity;
  return (subtotal * percent / 100).clamp(0, maxDiscount).toDouble();
}

int walletUseFor({required double payable, required double balance}) {
  if (payable <= 0 || balance <= 0) return 0;
  final capped = payable < balance ? payable : balance;
  return capped.floor();
}

double payableTotalFor({
  required double subtotal,
  required double deliveryFee,
  required double discount,
  required double walletUsed,
  double tip = 0,
}) {
  return subtotal + deliveryFee - discount - walletUsed + tip;
}

const tipOptions = [10, 20, 30, 50];

bool chargedDiffersFromPromise(double promised, double charged) {
  return (charged - promised).abs() > 0.5;
}
