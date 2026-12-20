// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for app fonts.

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

class AppFonts {
  AppFonts._();

  static const String directory = 'assets/fonts';

  static const Map<String, String> licences = {
    'Poppins': '$directory/OFL-Poppins.txt',
    'Playfair Display': '$directory/OFL-PlayfairDisplay.txt',
  };

  static const List<FontWeight> firstFrameWeights = [
    FontWeight.w400,
    FontWeight.w500,
    FontWeight.w600,
    FontWeight.w600,
  ];

  static const Duration patience = Duration(seconds: 3);

  static Future<void> prepare() async {
    GoogleFonts.config.allowRuntimeFetching = false;

    LicenseRegistry.addLicense(() async* {
      for (final entry in licences.entries) {
        final text = await rootBundle.loadString(entry.value);
        yield LicenseEntryWithLineBreaks([entry.key], text);
      }
    });

    try {
      final faces = [
        for (final weight in firstFrameWeights)
          GoogleFonts.poppins(fontWeight: weight),
      ];
      await GoogleFonts.pendingFonts(faces).timeout(patience);
    } catch (e) {
      debugPrint('Fonts were not ready for the first frame: $e');
    }
  }
}
