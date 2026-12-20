// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for constants.

import 'package:material_ui/material_ui.dart';

class AppConstants {
  static const String appName = 'Infinity';
  static const String tagline =
      'Same-day delivery for everything your home needs';

  static const Color primaryColor = Color(0xFFFF7A1A);

  /// Ink on top of [primaryColor]. Orange is a light surface, so text and
  /// icons on it are always white — one constant, no screen decides otherwise.
  static const Color onPrimaryColor = Colors.white;
  static const Color accentColor = Color(0xFF879BA5);
  static const Color blackColor = Color(0xFF0B0B0F);
  static const Color backgroundColor = Color(0xFFF7F7F7);
  static const Color cardColor = Colors.white;
  static const Color textPrimaryColor = Color(0xFF20252E);
  static const Color textSecondaryColor = Color(0xFF6E6E6E);
  static const Color dangerColor = Color(0xFFE53935);
  static const Color successColor = Color(0xFF43A047);

  static const Color vegGreen = Color(0xFF237A35);
  static const Color nonVegRed = Color(0xFFD32F2F);
  static const Color discountBlue = Color(0xFF2F6FC9);
  static const Color cardBorder = Color(0xFFE3E6EB);
  static const Color imageBackground = Color(0xFFF8F8F8);

  static const LinearGradient headerGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFFFFF), Color(0xFFF7F7F7)],
  );

  static const LinearGradient homeHeaderGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFF7D8), Color(0xFFFFE7A1)],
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

  static const double cardRadius = 10.0;
  static const double buttonRadius = 10.0;
  static const double imageRadius = 10.0;

  static const double mobileBreakpoint = 500;
  static const double tabletBreakpoint = 899;
}
