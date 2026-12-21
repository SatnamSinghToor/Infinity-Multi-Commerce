// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Automated tests for security pins test.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  group('session storage', () {
    test('auth provider keeps the session in SessionStore, not prefs', () {
      final src = read('lib/providers/auth_provider.dart');
      expect(src, contains('SessionStore'));

      expect(src, isNot(contains("getString('supabase_session')")));
      expect(src, isNot(contains("setString('supabase_session'")));
      expect(src, isNot(contains('setString(_sessionKey')));
    });

    test('SessionStore uses the keystore-backed options', () {
      final src = read('lib/services/session_store.dart');
      expect(src, contains('FlutterSecureStorage'));
      expect(src, contains('first_unlock_this_device'));
    });

    test('flutter_secure_storage is a dependency', () {
      expect(read('pubspec.yaml'), contains('flutter_secure_storage:'));
    });
  });

  group('phone login', () {
    test('the edge function rate limits per phone and per ip', () {
      final src = read('supabase/functions/phone-login/index.ts');
      expect(src, contains('login_rate_hit'));
      expect(src, contains('too_many_attempts'));
      expect(src, contains('x-forwarded-for'));
      expect(src, contains('429'));
    });

    test('the rate-limit function is in the migration chain', () {
      final dir = Directory('supabase/migrations');
      final files = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('_login_rate_limit.sql'))
          .toList();
      expect(files, hasLength(1));
      final sql = files.single.readAsStringSync();
      expect(sql, contains('function public.login_rate_hit'));
      expect(sql, contains('revoke all on function public.login_rate_hit'));
    });

    test('the app has words for being rate limited', () {
      final src = read('lib/providers/auth_provider.dart');
      expect(src, contains("'too_many_attempts'"));
    });
  });

  group('push permission', () {
    test('is not requested at launch', () {
      final src = read('lib/services/push_service.dart');
      final start = src.indexOf('static Future<void> start(');
      final askPermission = src.indexOf('static Future<void> askPermission(');
      expect(start, greaterThan(-1));
      expect(askPermission, greaterThan(-1));
      final startBody = src.substring(start, askPermission);
      expect(startBody, isNot(contains('requestPermission()')));
    });

    test('is requested once a user is signed in', () {
      final src = read('lib/screens/root_router.dart');
      expect(src, contains('PushService.askPermission()'));
    });
  });

  group('supabase client', () {
    test('url and key can come from dart-defines', () {
      final src = read('lib/services/supabase_service.dart');
      expect(src, contains("'SUPABASE_URL'"));
      expect(src, contains("'SUPABASE_ANON_KEY'"));
      expect(src, contains('String.fromEnvironment('));
      expect(src, contains('static set client('));
    });
  });

  group('catalogue', () {
    test('products load in bounded pages', () {
      final src = read('lib/providers/product_provider.dart');
      // The catalogue asks the server for one page at a time.
      expect(src, contains('static const int pageSize'));
      expect(src, contains("'p_page': page"));
      expect(src, contains("'p_page_size': pageSize"));
    });
  });
}
