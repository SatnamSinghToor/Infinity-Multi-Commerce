// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Automated tests for theme mode test.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:infinity/utils/constants.dart';
import 'package:infinity/utils/tokens.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  const colourNames = [
    'primaryColor',
    'accentColor',
    'blackColor',
    'backgroundColor',
    'cardColor',
    'textPrimaryColor',
    'textSecondaryColor',
    'dangerColor',
    'successColor',
    'headerGradient',
  ];

  final colourPattern = RegExp('AppConstants\\.(${colourNames.join('|')})\\b');

  Set<String> filesNamingColours() => {
    for (final file
        in Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))
            .where((f) => colourPattern.hasMatch(f.readAsStringSync())))
      file.path.replaceAll(r'\', '/'),
  };

  test('the light palette and the constants agree while both are drawn', () {
    expect(AppTokens.light.surface, AppConstants.backgroundColor);
    expect(AppTokens.light.card, AppConstants.cardColor);
    expect(AppTokens.light.field, AppConstants.cardColor);
    expect(AppTokens.light.textPrimary, AppConstants.textPrimaryColor);
    expect(AppTokens.light.textSecondary, AppConstants.textSecondaryColor);
    expect(AppTokens.light.primary, AppConstants.primaryColor);
    expect(AppTokens.light.onPrimary, AppConstants.onPrimaryColor);
    expect(AppTokens.light.accent, AppConstants.accentColor);
    expect(AppTokens.light.danger, AppConstants.dangerColor);
    expect(AppTokens.light.success, AppConstants.successColor);
  });

  test('the dark palette is a different look, not a copy', () {
    expect(AppTokens.dark.surface, isNot(AppTokens.light.surface));
    expect(AppTokens.dark.card, isNot(AppTokens.light.card));
    expect(AppTokens.dark.textPrimary, isNot(AppTokens.light.textPrimary));
    expect(AppTokens.dark.onPrimary, AppTokens.light.onPrimary);
  });

  const backlog = 86;

  test('the pile of screens naming their own colours only shrinks', () {
    final files = filesNamingColours();
    final over = files.toList()..sort();

    expect(
      files.length,
      lessThanOrEqualTo(backlog),
      reason: 'backlog is $backlog, ${files.length} files name colours: $over',
    );
  });

  test('dark cannot ship while any of them are left', () {
    final pinnedToLight = read('lib/main.dart')
        .contains('themeMode: ThemeMode.light');
    final files = filesNamingColours();
    final left = files.toList()..sort();

    if (pinnedToLight) {
      expect(
        files,
        isNotEmpty,
        reason:
            'nothing left to migrate — flip the theme mode and delete '
            'this guard',
      );
    } else {
      expect(
        files,
        isEmpty,
        reason:
            'the app would follow the system into dark, but these files '
            'still draw their own colours: $left',
      );
    }
  });
}
