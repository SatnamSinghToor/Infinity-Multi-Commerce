// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for tokens.

library;

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

class AppSpacing {
  const AppSpacing._();

  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;

  static const double gutter = lg;

  static const double listGap = md;

  static const double cardPadding = lg;

  static const double sectionGap = md;
}

class AppRadius {
  const AppRadius._();

  static const double sm = 8;
  static const double md = 10;
  static const double lg = 10;
  static const double xl = 20;
  static const double button = 10;

  static const double pill = 999;

  static const BorderRadius card = BorderRadius.all(Radius.circular(10));
  static const BorderRadius field = BorderRadius.all(Radius.circular(10));
  static const BorderRadius action = BorderRadius.all(Radius.circular(10));
  static const BorderRadius sheet = BorderRadius.vertical(
    top: Radius.circular(xl),
  );
}

class AppControl {
  const AppControl._();

  static const double sm = 48;

  static const double md = 48;

  static const double lg = 52;

  static const EdgeInsets padding = EdgeInsets.symmetric(
    horizontal: 18,
    vertical: 10,
  );
}

class AppDurations {
  const AppDurations._();

  static const Duration fast = Duration(milliseconds: 150);

  static const Duration base = Duration(milliseconds: 250);

  static const Duration slow = Duration(milliseconds: 450);
}

/// The type scale. Every size in the app comes from here:
///
///   display 28 · hero numbers, one per screen
///   title 21 · screen and sheet titles
///   appBarTitle 19 · app bar titles
///   stat 20 · dashboard figures (three to a row)
///   heading 16 · section headers
///   body 14.5 · everything else
///   caption 12.5 · meta lines
///
/// Weights stop at w600: the heaviest ink in the app is w600, so a screen
/// that wants emphasis grows the size or changes the colour, not the weight.
class AppType {
  const AppType._();

  static TextStyle get display => GoogleFonts.poppins(
    fontSize: 28,
    fontWeight: FontWeight.w600,
    height: 1.2,
  );

  static TextStyle get title => GoogleFonts.poppins(
    fontSize: 21,
    fontWeight: FontWeight.w600,
    height: 1.25,
  );

  static TextStyle get stat => GoogleFonts.poppins(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    height: 1.15,
  );

  static TextStyle get appBarTitle => GoogleFonts.poppins(
    fontSize: 19,
    fontWeight: FontWeight.w600,
    height: 1.25,
  );

  static TextStyle get heading => GoogleFonts.poppins(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );

  static TextStyle get body => GoogleFonts.poppins(
    fontSize: 14.5,
    fontWeight: FontWeight.w500,
    height: 1.4,
  );

  static TextStyle get bodyBold => GoogleFonts.poppins(
    fontSize: 14.5,
    fontWeight: FontWeight.w600,
    height: 1.4,
  );

  static TextStyle get label => GoogleFonts.poppins(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );

  static TextStyle get caption => GoogleFonts.poppins(
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
    height: 1.35,
  );
}

class AppTokens extends ThemeExtension<AppTokens> {
  final Color surface;

  final Color surfaceAlt;

  final Color card;

  final Color field;

  final Color textPrimary;
  final Color textSecondary;

  final Color border;

  final Color primary;

  /// The ink that sits on [primary]. Orange is a light surface in both themes,
  /// so anything written on it is white, never the body colour.
  final Color onPrimary;
  final Color accent;
  final Color danger;
  final Color success;

  const AppTokens({
    required this.surface,
    required this.surfaceAlt,
    required this.card,
    required this.field,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
    required this.primary,
    required this.onPrimary,
    required this.accent,
    required this.danger,
    required this.success,
  });

  static const AppTokens light = AppTokens(
    surface: Color(0xFFF7F7F7),
    surfaceAlt: Color(0xFFF2F2F2),
    card: Color(0xFFFFFFFF),
    field: Color(0xFFFFFFFF),

    textPrimary: Color(0xFF20252E),
    textSecondary: Color(0xFF6E6E6E),
    border: Color(0xFFEBEBEB),
    primary: Color(0xFFFF7A1A),
    onPrimary: Color(0xFFFFFFFF),
    accent: Color(0xFF879BA5),
    danger: Color(0xFFE53935),
    success: Color(0xFF43A047),
  );

  static const AppTokens dark = AppTokens(
    surface: Color(0xFF141110),
    surfaceAlt: Color(0xFF1D1917),
    card: Color(0xFF1F1B19),
    field: Color(0xFF262120),
    textPrimary: Color(0xFFF4EFE8),
    textSecondary: Color(0xFFA79C90),
    border: Color(0xFF332C28),
    primary: Color(0xFFFFA06B),
    onPrimary: Color(0xFFFFFFFF),
    accent: Color(0xFFB2C0C7),
    danger: Color(0xFFEF5350),
    success: Color(0xFF66BB6A),
  );

  @override
  AppTokens copyWith({
    Color? surface,
    Color? surfaceAlt,
    Color? card,
    Color? field,
    Color? textPrimary,
    Color? textSecondary,
    Color? border,
    Color? primary,
    Color? onPrimary,
    Color? accent,
    Color? danger,
    Color? success,
  }) {
    return AppTokens(
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      card: card ?? this.card,
      field: field ?? this.field,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      border: border ?? this.border,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      accent: accent ?? this.accent,
      danger: danger ?? this.danger,
      success: success ?? this.success,
    );
  }

  @override
  AppTokens lerp(covariant AppTokens? other, double t) {
    if (other == null) return this;
    return AppTokens(
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      card: Color.lerp(card, other.card, t)!,
      field: Color.lerp(field, other.field, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      border: Color.lerp(border, other.border, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      success: Color.lerp(success, other.success, t)!,
    );
  }
}

extension AppTokensX on BuildContext {
  AppTokens get tokens =>
      Theme.of(this).extension<AppTokens>() ?? AppTokens.light;
}
