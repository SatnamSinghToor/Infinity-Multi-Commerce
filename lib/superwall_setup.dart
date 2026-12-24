// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-24T00:00:00Z | Description: Superwall SDK startup and event tracking.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:superwallkit_flutter/superwallkit_flutter.dart';

bool superwallReady = false;

void configureSuperwall() {
  if (kIsWeb) return;
  if (defaultTargetPlatform != TargetPlatform.iOS &&
      defaultTargetPlatform != TargetPlatform.android) {
    return;
  }

  const iosKey = String.fromEnvironment('SUPERWALL_IOS_API_KEY');
  const androidKey = String.fromEnvironment('SUPERWALL_ANDROID_API_KEY');
  final key = defaultTargetPlatform == TargetPlatform.iOS
      ? iosKey
      : androidKey;
  if (key.isEmpty || !key.startsWith('pk_')) return;

  superwallReady = false;
  try {
    Superwall.configure(key, completion: () async {
      try {
        superwallReady =
            await Superwall.shared.getConfigurationStatus() ==
            ConfigurationStatus.configured;
      } catch (_) {}
    });
  } catch (_) {
    superwallReady = false;
  }
}

Future<void> recordOnboardingCompleted() async {
  if (!superwallReady) return;
  try {
    final result = await Superwall.shared.getPresentationResult(
      'app_metric_onboarding_completed',
    );
    if (result is PlacementNotFoundPresentationResult) {
      await Superwall.shared.registerPlacement(
        'app_metric_onboarding_completed',
      );
    }
  } catch (_) {}
}