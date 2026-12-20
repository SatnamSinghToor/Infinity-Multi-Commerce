// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for google auth service.

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase/supabase.dart'
    show AuthException, AuthResponse, OAuthProvider;

import 'supabase_service.dart';

class GoogleAuthService {
  const GoogleAuthService._();

  static const _serverClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );

  static bool get isConfigured => _serverClientId.isNotEmpty;

  static bool _initialized = false;

  static Future<void> _ensureInitialized() async {
    if (_initialized) return;
    await GoogleSignIn.instance.initialize(
      serverClientId: _serverClientId.isEmpty ? null : _serverClientId,
    );
    _initialized = true;
  }

  static Future<AuthResponse?> signIn() async {
    if (!isConfigured) {
      throw const AuthException(
        'Google sign-in is not set up yet on this build.',
      );
    }
    final account = await _authenticateOrNull();
    if (account == null) return null;

    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw const AuthException(
        "Google didn't return a usable sign-in token. Try again.",
      );
    }

    String? accessToken;
    try {
      final authorization = await account.authorizationClient
          .authorizationForScopes(const ['email']);
      accessToken = authorization?.accessToken;
    } catch (e) {
      debugPrint('Google authorization token lookup failed: $e');
    }

    return SupabaseService.client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: accessToken,
    );
  }

  static Future<GoogleSignInAccount?> _authenticateOrNull() async {
    try {
      await _ensureInitialized();
      return await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      throw AuthException(
        e.description ?? 'Google sign-in failed (${e.code.name}).',
      );
    }
  }

  static Future<void> signOut() async {
    try {
      await _ensureInitialized();
      await GoogleSignIn.instance.signOut();
    } catch (e) {
      debugPrint('Google sign-out failed: $e');
    }
  }
}
