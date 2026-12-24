// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for constants.

import 'package:material_ui/material_ui.dart';

class AppConstants {
  static const String appName = 'Infinity';
  static const String tagline =
      'Same-day delivery for everything your home needs';

  static const Color primaryColor = Color(0xFF0E9F18);
  static const Color accentColor = Color(0xFFE7E87F);

  /// Ink on top of [primaryColor]. Always white.
  static const Color onPrimaryColor = Colors.white;
  static const Color blackColor = Color(0xFF0B0B0F);
  static const Color backgroundColor = Color(0xFFF5F7FB);
  static const Color cardColor = Colors.white;
  static const Color textPrimaryColor = Color(0xFF171C17);
  static const Color textSecondaryColor = Color(0xFF6E7671);
  static const Color dangerColor = Color(0xFFE53935);
  static const Color successColor = Color(0xFF0E9F18);

  static const Color vegGreen = Color(0xFF237A35);
  static const Color nonVegRed = Color(0xFFD32F2F);
  static const Color discountBlue = Color(0xFF2F6FC9);
  static const Color cardBorder = Color(0xFFE4E8E4);
  static const Color imageBackground = Color(0xFFF8F8F8);
  // Single named colour used by both the home header gradient end and the
  // rest of the home screen, so the two can never drift apart.
  static const Color homePageBackground = Color(0xFFF7F8FA);
  static const Color homeHeaderEnd = homePageBackground;

  // New colors matching reference design (green gradient, lightning bolt)
  static const Color headerGreen = Color(0xFF0E9F18);
  static const Color lightGreen = Color(0xFFE9F6E8);
  static const Color addressPinGreen = Color(0xFF0E9F18);
  static const Color lightningGreen = Color(0xFF0E9F18);
  static const Color brandGreen = Color(0xFF0E9F18);

  static const LinearGradient headerGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFFFFF), Color(0xFFF5F7FB)],
  );

  static const LinearGradient homeHeaderGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFEEF2A8), Color(0xFFE7EC8D), Color(0xFFF3F5CF)],
    stops: [0, 0.62, 1],
  );

  static const LinearGradient promoGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF0E9F18), Color(0xFFE9F6E8)],
  );

  static const List<String> popularBrands = [
    'Apple',
    'Samsung',
    'Sony',
    'LG',
    'HP',
    'Dell',
    'Lenovo',
    'Asus',
    'Xiaomi',
    'OnePlus',
    'realme',
    'boAt',
    'Nike',
    'Adidas',
    'Puma',
    "Levi's",
    'Nestlé',
    'Amul',
    'Britannia',
    'Parle',
    'Tata',
    'ITC',
    "Haldiram's",
    'Maggi',
    "Lay's",
    'Coca-Cola',
    'Pepsi',
    'Cadbury',
    'Mother Dairy',
    'Dabur',
    'Patanjali',
    'Hindustan Unilever',
    'Colgate',
    'Dettol',
    'Godrej',
    'Surf Excel',
    'Tide',
    'Fortune',
    'Aashirvaad',
    'MDH',
    'Everest',
    "Kellogg's",
    'Bisleri',
    'Red Bull',
  ];

  static const double cardRadius = 14.0;
  static const double buttonRadius = 12.0;
  static const double imageRadius = 14.0;

  static const double mobileBreakpoint = 500;
  static const double tabletBreakpoint = 899;
}
