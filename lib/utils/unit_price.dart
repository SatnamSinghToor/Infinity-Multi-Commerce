// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T00:00:00Z | Description: Derives a per-100-unit price label from a pack size.

/// Returns a label such as `₹98/100 ml` or `₹20/100 g` when [unit] names a
/// measurable pack size. Returns null for counts ("pcs", "2 pcs") or sizes that
/// carry no quantity, because there is nothing honest to divide by.
String? unitPriceLabel(String unit, double price) {
  if (price <= 0) return null;
  final match = RegExp(
    r'^\s*(\d+(?:[.,]\d+)?)\s*(kilograms|kilogram|litres|liters|litre|liter|grams|gram|gms|ml|kg|gm|g|l)(?![a-z])',
    caseSensitive: false,
  ).firstMatch(unit.trim());
  if (match == null) return null;

  final quantity = double.tryParse(match.group(1)!.replaceAll(',', '.'));
  if (quantity == null || quantity <= 0) return null;

  final rawUnit = match.group(2)!.toLowerCase();
  final double baseQuantity;
  final String baseLabel;
  switch (rawUnit) {
    case 'ml':
      baseQuantity = quantity;
      baseLabel = 'ml';
    case 'l':
    case 'litre':
    case 'liter':
    case 'litres':
    case 'liters':
      baseQuantity = quantity * 1000;
      baseLabel = 'ml';
    case 'g':
    case 'gm':
    case 'gms':
    case 'gram':
    case 'grams':
      baseQuantity = quantity;
      baseLabel = 'g';
    default:
      baseQuantity = quantity * 1000;
      baseLabel = 'g';
  }

  final perHundred = price / (baseQuantity / 100);
  final rounded = (perHundred * 100).round() / 100;
  final text = rounded == rounded.roundToDouble()
      ? rounded.toStringAsFixed(0)
      : rounded.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
  return '₹$text/100 $baseLabel';
}
