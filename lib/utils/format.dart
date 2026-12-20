// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for format.

import 'package:intl/intl.dart';

String formatRupees(num amount) {
  final whole = amount == amount.roundToDouble();
  final formatter = NumberFormat.decimalPatternDigits(
    locale: 'en_IN',
    decimalDigits: whole ? 0 : 2,
  );
  return '₹${formatter.format(amount)}';
}
