// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-21T08:40:00Z | Description: Backend switch for the Supabase to Firebase migration.

/// Which backend the app reads from.
///
/// `flutter build apk --dart-define=BACKEND=firebase` switches the catalogue
/// read path to Firestore. The default stays on Supabase, so existing builds,
/// CI and every screen that has not been ported yet keep working unchanged.
class BackendConfig {
  const BackendConfig._();

  static const String _backend = String.fromEnvironment(
    'BACKEND',
    defaultValue: 'supabase',
  );

  /// True when the catalogue should be read from Firestore.
  static bool get useFirestore => _backend.trim().toLowerCase() == 'firebase';

  /// For the debug banner and the logs.
  static String get name => useFirestore ? 'firestore' : 'supabase';
}
