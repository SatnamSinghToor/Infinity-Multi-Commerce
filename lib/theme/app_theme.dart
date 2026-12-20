// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for app theme.

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../utils/constants.dart';
import '../utils/tokens.dart';

final TextStyle _buttonTextStyle = GoogleFonts.poppins(
  fontWeight: FontWeight.w500,
  fontSize: 14.5,
);

const OutlineInputBorder _fieldBorder = OutlineInputBorder(
  borderRadius: AppRadius.field,
);

ThemeData buildAppTheme() {
  final baseTextTheme = ThemeData.light().textTheme;
  final colorScheme = ColorScheme.fromSeed(
    seedColor: AppConstants.primaryColor,
    primary: AppConstants.primaryColor,
    onPrimary: AppConstants.onPrimaryColor,
    onPrimaryContainer: AppConstants.onPrimaryColor,
    secondary: AppConstants.accentColor,
  );

  return ThemeData(
    useMaterial3: true,

    fontFamily: 'Poppins',
    colorScheme: colorScheme,
    extensions: const [AppTokens.light],
    scaffoldBackgroundColor: AppConstants.backgroundColor,
    textTheme: baseTextTheme.apply(
      bodyColor: AppConstants.textPrimaryColor,
      displayColor: AppConstants.textPrimaryColor,

      fontFamily: 'Poppins',
      fontFamilyFallback: const ['Poppins'],
    ),

    appBarTheme: AppBarTheme(
      backgroundColor: AppConstants.backgroundColor,
      foregroundColor: AppConstants.textPrimaryColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      iconTheme: const IconThemeData(color: AppConstants.textPrimaryColor),
      actionsIconTheme: const IconThemeData(
        color: AppConstants.textPrimaryColor,
      ),
      titleTextStyle: GoogleFonts.poppins(
        fontSize: 19,
        fontWeight: FontWeight.w600,
        color: AppConstants.textPrimaryColor,
      ),
    ),

    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (context) =>
          const Icon(Iconsax.arrow_left_copy, size: 24),
    ),

    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: AppConstants.cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),

    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.button),
      ),
    ),

    elevatedButtonTheme: ElevatedButtonThemeData(style: _primaryButton()),
    filledButtonTheme: FilledButtonThemeData(style: _primaryButton()),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppConstants.textPrimaryColor,
        side: const BorderSide(color: AppConstants.cardBorder, width: 1),
        minimumSize: const Size(64, AppControl.md),
        padding: AppControl.padding,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: _buttonTextStyle,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppConstants.textPrimaryColor,
        textStyle: _buttonTextStyle,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: AppConstants.textSecondaryColor,
        minimumSize: const Size(AppControl.md, AppControl.md),
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppConstants.cardColor,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      titleTextStyle: GoogleFonts.poppins(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: AppConstants.textPrimaryColor,
      ),
      contentTextStyle: GoogleFonts.poppins(
        fontSize: 14,
        color: AppConstants.textSecondaryColor,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppConstants.cardColor,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.sheet),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF252525),
      contentTextStyle: GoogleFonts.poppins(fontSize: 13, color: Colors.white),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actionTextColor: const Color(0xFFFFB37A),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppConstants.primaryColor,
      foregroundColor: AppConstants.onPrimaryColor,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppConstants.cardColor,
      hintStyle: GoogleFonts.poppins(
        color: AppConstants.textSecondaryColor.withValues(alpha: 0.78),
        fontSize: 13.5,
      ),
      labelStyle: GoogleFonts.poppins(
        color: AppConstants.textSecondaryColor,
        fontSize: 13.5,
      ),
      floatingLabelStyle: GoogleFonts.poppins(
        color: AppConstants.primaryColor,
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
      ),
      border: _fieldBorder.copyWith(
        borderSide: const BorderSide(color: Color(0xFFEBEBEB)),
      ),
      enabledBorder: _fieldBorder.copyWith(
        borderSide: const BorderSide(color: Color(0xFFEBEBEB)),
      ),
      focusedBorder: _fieldBorder.copyWith(
        borderSide: const BorderSide(
          color: AppConstants.primaryColor,
          width: 1.5,
        ),
      ),
      errorBorder: _fieldBorder.copyWith(
        borderSide: const BorderSide(color: AppConstants.dangerColor),
      ),
      focusedErrorBorder: _fieldBorder.copyWith(
        borderSide: const BorderSide(
          color: AppConstants.dangerColor,
          width: 1.5,
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
  );
}

ButtonStyle _primaryButton() => ElevatedButton.styleFrom(
  backgroundColor: AppConstants.primaryColor,
  foregroundColor: AppConstants.onPrimaryColor,
  disabledBackgroundColor: const Color(0xFFE4E6E8),
  disabledForegroundColor: AppConstants.textSecondaryColor,
  elevation: 0,
  minimumSize: const Size(64, AppControl.md),
  padding: AppControl.padding,
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
  textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w500, fontSize: 14.5),
);
