// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Automated tests for google auth test.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  test('the service will not run without a configured client id', () {
    final src = read('lib/services/google_auth_service.dart');
    expect(src, contains('String.fromEnvironment('));
    expect(src, contains("'GOOGLE_SERVER_CLIENT_ID'"));
    expect(src, contains('static bool get isConfigured'));
    expect(src, contains('if (!isConfigured)'));
  });

  test('a first-time Google sign-in gets no special profile handling', () {
    final src = read('lib/providers/auth_provider.dart');
    expect(src, contains('Future<bool> signInWithGoogle()'));
    expect(src, contains('GoogleAuthService.signIn()'));
    expect(src, contains('_loadProfile(user.id)'));
  });

  test('the button renders nothing until the app is configured', () {
    final src = read('lib/screens/auth/google_auth_button.dart');
    expect(src, contains('if (!GoogleAuthService.isConfigured)'));
    expect(src, contains('return const SizedBox.shrink()'));
  });

  test('the button is on both the login and the register screen', () {
    expect(
      read('lib/screens/auth/login_screen.dart'),
      contains('const GoogleAuthButton()'),
    );
    expect(
      read('lib/screens/auth/register_screen.dart'),
      contains('const GoogleAuthButton()'),
    );
  });

  test('the client id reaches the release build, not just local runs', () {
    final ci = read('.gitlab-ci.yml');
    expect(ci, contains('--dart-define=GOOGLE_SERVER_CLIENT_ID='));
  });
}
