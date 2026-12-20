// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for supabase service.

import 'package:flutter/foundation.dart';
import 'package:supabase/supabase.dart';

class SupabaseService {
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://rtceqrzicxrxaajfrerl.supabase.co',
  );
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InJ0Y2VxcnppY3hyeGFhamZyZXJsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODgwMTQ1ODYsImV4cCI6MjEwMzU5MDU4Nn0.sq_6imej_OhQYDXMEcZfkxyIuRKSxDYnqQCo-lWccL4',
  );

  static SupabaseClient? _client;

  static SupabaseClient get client => _client ??= SupabaseClient(
    supabaseUrl,
    supabaseAnonKey,

    authOptions: const AuthClientOptions(
      authFlowType: AuthFlowType.implicit,

      autoRefreshToken: true,
    ),
  );

  @visibleForTesting
  static set client(SupabaseClient value) => _client = value;

  @visibleForTesting
  static void reset() => _client = null;
}
