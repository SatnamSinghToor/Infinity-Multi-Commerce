// Legacy entry point kept so older imports keep compiling.
// The app now runs on Firebase through [FirebaseService].

import 'firebase_service.dart';

export 'firebase_service.dart';

@Deprecated('Use FirebaseService instead.')
typedef SupabaseService = FirebaseService;
