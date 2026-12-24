// Firestore-backed compatibility layer.
//
// The app was written against the Supabase client (PostgREST style queries,
// Realtime streams, Storage buckets, RPCs and edge functions). This library
// keeps the same call shapes but talks to Firebase: Firebase Auth, Cloud
// Firestore, Firebase Storage and Firebase Cloud Functions.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart' as cf;
import 'package:firebase_auth/firebase_auth.dart' as fa;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart' as fs;
import 'package:flutter/foundation.dart';

const String kFirebaseStorageBucket = 'infinity-store-org.firebasestorage.app';
const String kFunctionsRegion = 'asia-south1';

// ---------------------------------------------------------------------------
// Exceptions and small data types (same names as the Supabase client)
// ---------------------------------------------------------------------------

class PostgrestException implements Exception {
  final String message;
  final String? code;
  final String? details;
  final String? hint;

  const PostgrestException(this.message, {this.code, this.details, this.hint});

  @override
  String toString() =>
      'PostgrestException(message: $message, code: $code, details: $details, hint: $hint)';
}

class AuthException implements Exception {
  final String message;
  final String? statusCode;
  final String? code;

  const AuthException(this.message, {this.statusCode, this.code});

  @override
  String toString() => message;
}

class AuthRetryableFetchException extends AuthException {
  const AuthRetryableFetchException(super.message) : super(statusCode: '503');
}

class FunctionException implements Exception {
  final int status;
  final Object? details;
  final String? reason;
  final String? message;

  const FunctionException({
    this.status = 500,
    this.details,
    this.reason,
    this.message,
  });

  factory FunctionException.fromCloud(cf.FirebaseFunctionsException e) {
    return FunctionException(
      status: _statusForFunctionsCode(e.code),
      details: e.details,
      reason: e.code,
      message: e.message,
    );
  }

  @override
  String toString() =>
      'FunctionException(status: $status, reason: $reason, message: $message)';
}

int _statusForFunctionsCode(String code) {
  switch (code) {
    case 'invalid-argument':
      return 400;
    case 'failed-precondition':
      return 412;
    case 'out-of-range':
      return 400;
    case 'unauthenticated':
      return 401;
    case 'permission-denied':
      return 403;
    case 'not-found':
      return 404;
    case 'already-exists':
      return 409;
    case 'resource-exhausted':
      return 429;
    case 'aborted':
      return 409;
    case 'internal':
      return 500;
    case 'data-loss':
      return 500;
    case 'unimplemented':
      return 501;
    case 'unavailable':
      return 503;
    case 'deadline-exceeded':
      return 504;
    default:
      return 500;
  }
}

class FileOptions {
  final String? contentType;
  final bool upsert;
  final String? cacheControl;

  const FileOptions({this.contentType, this.upsert = false, this.cacheControl});
}

class UserAttributes {
  final String? email;
  final String? phone;
  final String? password;
  final Map<String, dynamic>? data;
  final String? nonce;

  const UserAttributes({
    this.email,
    this.phone,
    this.password,
    this.data,
    this.nonce,
  });
}

enum AuthChangeEvent {
  initialSession,
  signedIn,
  signedOut,
  tokenRefreshed,
}

class CompatUser {
  final String id;
  final String? email;
  final String? phone;

  const CompatUser({required this.id, this.email, this.phone});
}

class CompatSession {
  final String accessToken;
  final String refreshToken;
  final CompatUser user;
  final int? expiresAt; // seconds since epoch

  const CompatSession({
    required this.accessToken,
    this.refreshToken = '',
    required this.user,
    this.expiresAt,
  });

  bool get isExpired =>
      expiresAt != null &&
      DateTime.now().millisecondsSinceEpoch >= expiresAt! * 1000;

  Map<String, dynamic> toJson() => {
    'access_token': accessToken,
    'refresh_token': refreshToken,
    'expires_at': expiresAt,
    'user': {'id': user.id, 'email': user.email, 'phone': user.phone},
  };

  factory CompatSession.fromJson(Map<String, dynamic> json) {
    final user = json['user'];
    final map = user is Map ? Map<String, dynamic>.from(user) : <String, dynamic>{};
    return CompatSession(
      accessToken: json['access_token'] as String? ?? '',
      refreshToken: json['refresh_token'] as String? ?? '',
      expiresAt: (json['expires_at'] as num?)?.toInt(),
      user: CompatUser(
        id: map['id'] as String? ?? '',
        email: map['email'] as String?,
        phone: map['phone'] as String?,
      ),
    );
  }
}

class AuthState {
  final AuthChangeEvent event;
  final CompatSession? session;

  const AuthState({required this.event, this.session});
}

class AuthResponse {
  final CompatUser? user;
  final CompatSession? session;

  const AuthResponse({this.user, this.session});
}

class OAuthProvider {
  final String name;
  const OAuthProvider._(this.name);
  static const google = OAuthProvider._('google.com');
}

class FunctionResponse {
  final int status;
  final dynamic data;

  const FunctionResponse({this.status = 200, this.data});
}

class UrlResponse {
  final String? redirectType;
  const UrlResponse({this.redirectType});
}

// ---------------------------------------------------------------------------
// Realtime channel (Firestore collection snapshots)
// ---------------------------------------------------------------------------

enum PostgresChangeEvent { all }

class RealtimeChannel {
  final FirebaseCompatClient _client;
  final String name;
  final List<StreamSubscription<dynamic>> _subs = [];
  String? _table;
  void Function(dynamic payload)? _callback;

  RealtimeChannel(this._client, this.name);

  RealtimeChannel onPostgresChanges({
    required PostgresChangeEvent event,
    String schema = 'public',
    required String table,
    String? filter,
    required void Function(dynamic payload) callback,
  }) {
    _table = table;
    _callback = callback;
    return this;
  }

  RealtimeChannel subscribe([
    void Function(String status, Object? error)? callback,
  ]) {
    final db = _client.dbOrNull;
    final table = _table;
    if (db == null || table == null) {
      callback?.call('CHANNEL_ERROR', 'Firebase is not ready');
      return this;
    }
    try {
      _subs.add(
        db.collection(table).snapshots().listen(
          (snapshot) {
            _callback?.call({
              'eventType': 'CHANGE',
              'table': table,
              if (snapshot.docChanges.isNotEmpty)
                'event': snapshot.docChanges.first.type.name,
            });
          },
          onError: (Object e) => callback?.call('CHANNEL_ERROR', e),
        ),
      );
      callback?.call('SUBSCRIBED', null);
    } catch (e) {
      callback?.call('CHANNEL_ERROR', e);
    }
    return this;
  }

  Future<void> _cancel() async {
    for (final sub in _subs) {
      await sub.cancel();
    }
    _subs.clear();
  }
}

// ---------------------------------------------------------------------------
// Client
// ---------------------------------------------------------------------------

class FirebaseCompatClient {
  FirebaseFirestore get db => FirebaseFirestore.instance;

  FirebaseFirestore? get dbOrNull {
    if (Firebase.apps.isEmpty) return null;
    return FirebaseFirestore.instance;
  }

  late final CompatAuth auth = CompatAuth(this);
  late final CompatStorage storage = CompatStorage(this);
  late final CompatFunctions functions = CompatFunctions(this);

  CompatQueryBuilder from(String table) => CompatQueryBuilder(this, table);

  RealtimeChannel channel(String name) => RealtimeChannel(this, name);

  Future<void> removeChannel(RealtimeChannel channel) => channel._cancel();

  Future<dynamic> rpc(String name, {Map<String, dynamic>? params}) async {
    if (Firebase.apps.isEmpty) {
      throw const PostgrestException('Firebase is not initialized');
    }
    final functions = cf.FirebaseFunctions.instanceFor(region: kFunctionsRegion);
    try {
      final result = await functions.httpsCallable('api').call({
        'kind': 'rpc',
        'name': name,
        'params': params ?? const <String, dynamic>{},
      });
      return result.data;
    } on cf.FirebaseFunctionsException catch (e) {
      // Cloud Functions are not deployed yet (Spark plan): serve the read-only
      // catalog RPCs straight from Firestore so the store still renders.
      if ((name == 'browse_products' || name == 'search_products') &&
          (e.code == 'not-found' ||
              e.code == 'unavailable' ||
              e.code == 'internal' ||
              e.code == 'unimplemented')) {
        return _localCatalogRpc(name, params ?? const <String, dynamic>{});
      }
      throw PostgrestException(
        _messageFromDetails(e.details) ?? e.message ?? 'Request failed',
        code: e.code,
        details: e.details is Map ? jsonEncode(e.details) : '${e.details}',
      );
    }
  }
}

// ---------------------------------------------------------------------------
// Local catalog RPCs (client-side browse_products / search_products)
// ---------------------------------------------------------------------------

double _asNum(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.trim()) ?? fallback;
  return fallback;
}

String _normDate(dynamic v) {
  if (v == null) return '';
  final s = '$v';
  final d = DateTime.tryParse(s.replaceFirst(' ', 'T'));
  return (d ?? DateTime.fromMillisecondsSinceEpoch(0)).toUtc().toIso8601String();
}

Future<dynamic> _localCatalogRpc(
  String name,
  Map<String, dynamic> p,
) async {
  final db = FirebaseFirestore.instance;
  Future<List<Map<String, dynamic>>> load(String col) async {
    try {
      final snap = await db.collection(col).get();
      return snap.docs.map(_rowFromDoc).toList();
    } catch (_) {
      return <Map<String, dynamic>>[];
    }
  }

  final lists = await Future.wait([
    load('products'),
    load('categories'),
    load('profiles'),
    load('stores'),
  ]);
  final products = lists[0];
  final categories = lists[1];
  final profiles = lists[2];
  final stores = lists[3];

  final catMap = <String, Map<String, dynamic>>{
    for (final c in categories) '${c['id']}': c,
  };
  final sellers = <String, Map<String, dynamic>>{};
  for (final pr in profiles) {
    sellers['${pr['id']}'] = pr;
  }
  for (final s in stores) {
    final key = '${s['seller_id'] ?? s['id']}';
    sellers[key] = {...?sellers[key], ...s};
  }

  Set<String>? categoryIds;
  final rootCat = p['p_category_id'];
  if (rootCat != null && '$rootCat'.isNotEmpty) {
    final root = '$rootCat';
    if (p['p_include_subcategories'] == true) {
      categoryIds = {root};
      var changed = true;
      while (changed) {
        changed = false;
        for (final entry in catMap.entries) {
          final parent = entry.value['parent_id'];
          if (!categoryIds.contains(entry.key) &&
              parent != null &&
              categoryIds.contains('$parent')) {
            categoryIds.add(entry.key);
            changed = true;
          }
        }
      }
    } else {
      categoryIds = {root};
    }
  }

  final brands = (p['p_brands'] is List)
      ? (p['p_brands'] as List).map((e) => '$e'.toLowerCase()).toList()
      : null;
  final sellerId = p['p_seller_id'];
  final offersOnly = p['p_offers_only'] == true;
  final inStockOnly = p['p_in_stock_only'] == true;
  final minPrice = p['p_min_price'] != null ? _asNum(p['p_min_price']) : null;
  final maxPrice = p['p_max_price'] != null ? _asNum(p['p_max_price']) : null;
  final minRating = p['p_min_rating'] != null ? _asNum(p['p_min_rating']) : null;
  final tokens = name == 'search_products'
      ? '${p['p_query'] ?? ''}'
          .toLowerCase()
          .split(RegExp(r'\s+'))
          .where((t) => t.isNotEmpty)
          .toList()
      : const <String>[];

  final rows = <Map<String, dynamic>>[];
  for (final prod in products) {
    if (prod['is_active'] == false) continue;
    if (sellerId != null &&
        sellerId.toString().isNotEmpty &&
        '${prod['seller_id']}' != '$sellerId') {
      continue;
    }
    if (categoryIds != null &&
        !categoryIds.contains('${prod['category_id']}')) {
      continue;
    }
    if (brands != null &&
        brands.isNotEmpty &&
        !brands.contains('${prod['brand'] ?? ''}'.toLowerCase())) {
      continue;
    }
    final base = _asNum(prod['price']);
    final disc = prod['discount_price'] != null &&
            _asNum(prod['discount_price']) > 0
        ? _asNum(prod['discount_price'])
        : base;
    if (offersOnly && !(disc < base)) continue;
    if (inStockOnly && prod['stock'] != null && _asNum(prod['stock']) <= 0) {
      continue;
    }
    if (minPrice != null && disc < minPrice) continue;
    if (maxPrice != null && disc > maxPrice) continue;
    final rating = _asNum(prod['rating']);
    if (minRating != null && rating < minRating) continue;

    final cat = catMap['${prod['category_id']}'];
    final seller = sellers['${prod['seller_id']}'];
    final storeName =
        '${seller?['store_name'] ?? seller?['business_name'] ?? seller?['full_name'] ?? ''}';
    final categoryName = '${cat?['name'] ?? ''}';
    if (tokens.isNotEmpty) {
      final hay = '${prod['name'] ?? ''} ${prod['brand'] ?? ''} '
              '${prod['unit'] ?? ''} ${prod['description'] ?? ''} '
              '$categoryName $storeName'
          .toLowerCase();
      if (!tokens.every(hay.contains)) continue;
    }
    rows.add({
      'id': prod['id'],
      'name': prod['name'],
      'description': prod['description'],
      'original_price': base,
      'price': disc,
      'image_url': prod['image_url'],
      'image_urls': prod['image_urls'],
      'unit': prod['unit'],
      'rating': rating,
      'is_veg': prod['is_veg'],
      'stock': prod['stock'],
      'seller_id': prod['seller_id'],
      'brand': prod['brand'],
      'about_highlights': prod['about_highlights'],
      'category_name': categoryName,
      'store_name': storeName,
      'total_count': 0,
    });
  }

  final sort = '${p['p_sort'] ?? 'relevance'}';
  double priceOf(Map<String, dynamic> r) => _asNum(r['price']);
  double ratingOf(Map<String, dynamic> r) => _asNum(r['rating']);
  bool isOffer(Map<String, dynamic> r) =>
      priceOf(r) < _asNum(r['original_price']);
  int nameCmp(Map<String, dynamic> a, Map<String, dynamic> b) =>
      '${a['name'] ?? ''}'.toLowerCase().compareTo(
        '${b['name'] ?? ''}'.toLowerCase(),
      );

  if (sort == 'price_low' || sort == 'price_asc') {
    rows.sort((a, b) => priceOf(a).compareTo(priceOf(b)));
  } else if (sort == 'price_high' || sort == 'price_desc') {
    rows.sort((a, b) => priceOf(b).compareTo(priceOf(a)));
  } else if (sort == 'rating') {
    rows.sort((a, b) => ratingOf(b).compareTo(ratingOf(a)));
  } else if (sort == 'newest') {
    rows.sort(
      (a, b) => _normDate(b['created_at']).compareTo(_normDate(a['created_at'])),
    );
  } else if (sort == 'name') {
    rows.sort(nameCmp);
  } else if (tokens.isNotEmpty) {
    int score(Map<String, dynamic> r) {
      final n = '${r['name'] ?? ''}'.toLowerCase();
      final br = '${r['brand'] ?? ''}'.toLowerCase();
      var s = 0;
      for (final t in tokens) {
        if (n == t) {
          s += 100;
        } else if (n.startsWith(t)) {
          s += 50;
        } else if (n.contains(t)) {
          s += 20;
        }
        if (br.contains(t)) s += 10;
      }
      return s;
    }

    rows.sort((a, b) {
      final c = score(b).compareTo(score(a));
      if (c != 0) return c;
      return ratingOf(b).compareTo(ratingOf(a));
    });
  } else {
    rows.sort((a, b) {
      final o = (isOffer(b) ? 1 : 0).compareTo(isOffer(a) ? 1 : 0);
      if (o != 0) return o;
      final r = ratingOf(b).compareTo(ratingOf(a));
      if (r != 0) return r;
      return nameCmp(a, b);
    });
  }

  final size = _asNum(p['p_page_size'], 24).toInt().clamp(1, 100);
  final page = _asNum(p['p_page'], 1).toInt().clamp(1, 1 << 30);
  final total = rows.length;
  final start = (page - 1) * size;
  if (start >= total) return <Map<String, dynamic>>[];
  final end = (start + size) > total ? total : start + size;
  return [
    for (final r in rows.sublist(start, end)) {...r, 'total_count': total},
  ];
}

String? _messageFromDetails(Object? details) {
  if (details is Map) {
    for (final key in const ['message', 'error', 'reason']) {
      final value = details[key];
      if (value is String && value.isNotEmpty) return value;
    }
  }
  if (details is String && details.isNotEmpty) return details;
  return null;
}

// ---------------------------------------------------------------------------
// Auth (Firebase Authentication)
// ---------------------------------------------------------------------------

class CompatAuth {
  final FirebaseCompatClient _client;
  CompatSession? _session;
  bool _bound = false;
  StreamSubscription<fa.User?>? _tokenSub;
  final StreamController<AuthState> _states =
      StreamController<AuthState>.broadcast();

  CompatAuth(this._client) {
    _bind();
  }

  fa.FirebaseAuth? get _fb => Firebase.apps.isEmpty ? null : fa.FirebaseAuth.instance;

  fa.FirebaseAuth _require() {
    final fb = _fb;
    if (fb == null) {
      throw const AuthException('Firebase is not initialized');
    }
    return fb;
  }

  void _bind() {
    if (_bound) return;
    final fb = _fb;
    if (fb == null) return;
    _bound = true;
    _tokenSub = fb.idTokenChanges().listen((user) async {
      if (user == null) {
        _session = null;
        _emit(AuthChangeEvent.signedOut, null);
        return;
      }
      try {
        final session = await _buildSession(user);
        final wasSignedIn = _session != null;
        _session = session;
        _emit(
          wasSignedIn ? AuthChangeEvent.tokenRefreshed : AuthChangeEvent.signedIn,
          session,
        );
      } catch (_) {
        // Token lookup can fail while offline. Keep the last known session.
      }
    }, onError: (_) {});
  }

  void _emit(AuthChangeEvent event, CompatSession? session) {
    if (_states.isClosed) return;
    _states.add(AuthState(event: event, session: session));
  }

  CompatUser _toUser(fa.User user) =>
      CompatUser(id: user.uid, email: user.email, phone: user.phoneNumber);

  Future<CompatSession> _buildSession(fa.User user) async {
    var expiresAt = DateTime.now()
        .add(const Duration(hours: 1))
        .millisecondsSinceEpoch ~/ 1000;
    String token = '';
    try {
      token = await user.getIdToken() ?? '';
      final result = await user.getIdTokenResult();
      final expiry = result.expirationTime;
      if (expiry != null) {
        expiresAt = expiry.millisecondsSinceEpoch ~/ 1000;
      }
    } catch (_) {
      // Offline: keep a synthetic token and expiry.
    }
    return CompatSession(
      accessToken: token,
      user: _toUser(user),
      expiresAt: expiresAt,
    );
  }

  CompatUser? get currentUser {
    final user = _fb?.currentUser;
    return user == null ? null : _toUser(user);
  }

  CompatSession? get currentSession {
    final user = _fb?.currentUser;
    if (user == null) return null;
    return _session ??
        CompatSession(
          accessToken: '',
          user: _toUser(user),
          expiresAt: DateTime.now()
                  .add(const Duration(hours: 1))
                  .millisecondsSinceEpoch ~/
              1000,
        );
  }

  Stream<AuthState> get onAuthStateChange {
    final fb = _fb;
    if (fb == null) {
      return Stream.value(
        const AuthState(event: AuthChangeEvent.initialSession, session: null),
      );
    }
    _bind();
    return _states.stream;
  }

  AuthException _mapError(fa.FirebaseAuthException e) {
    switch (e.code) {
      case 'network-request-failed':
        return AuthRetryableFetchException(e.message ?? 'No internet connection');
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-credential':
      case 'invalid-email':
        return AuthException(
          'Invalid login credentials',
          statusCode: '400',
          code: e.code,
        );
      case 'email-already-in-use':
        return AuthException(
          'User already registered',
          statusCode: '400',
          code: e.code,
        );
      case 'weak-password':
        return AuthException(
          'Password should be at least 6 characters.',
          statusCode: '400',
          code: e.code,
        );
      case 'too-many-requests':
        return AuthException(
          'Too many attempts. Please wait a minute and try again.',
          statusCode: '429',
          code: e.code,
        );
      default:
        return AuthException(e.message ?? 'Authentication failed', code: e.code);
    }
  }

  Future<void> _ensureProfile(
    fa.User user, {
    String? fullName,
    String? phone,
  }) async {
    final db = _client.dbOrNull;
    if (db == null) return;
    try {
      final ref = db.collection('profiles').doc(user.uid);
      final snap = await ref.get();
      final name = (fullName ?? user.displayName ?? '').trim();
      if (!snap.exists) {
        await ref.set({
          'id': user.uid,
          'full_name': name,
          'phone': phone ?? user.phoneNumber ?? '',
          'role': 'customer',
          'avatar_url': '',
          'is_online': false,
          'is_active': true,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
        await db.collection('carts').doc(user.uid).set({
          'user_id': user.uid,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }, SetOptions(merge: true));
      } else {
        final data = snap.data() ?? const <String, dynamic>{};
        if (phone != null && phone.isNotEmpty && (data['phone'] ?? '') == '') {
          await ref.update({'phone': phone});
        }
      }
    } catch (_) {
      // Profile creation is best effort; callers reload it afterwards.
    }
  }

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    Map<String, dynamic>? data,
  }) async {
    final fb = _require();
    try {
      final cred = await fb.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = cred.user!;
      final fullName = (data?['full_name'] as String?)?.trim() ?? '';
      final phone = (data?['phone'] as String?)?.trim() ?? '';
      if (fullName.isNotEmpty) {
        try {
          await user.updateDisplayName(fullName);
        } catch (e) {
          debugPrint('updateDisplayName failed: $e');
        }
      }
      await _ensureProfile(user, fullName: fullName, phone: phone);
      final session = await _buildSession(user);
      _session = session;
      return AuthResponse(user: _toUser(user), session: session);
    } on fa.FirebaseAuthException catch (e) {
      throw _mapError(e);
    }
  }

  Future<AuthResponse> signInWithPassword({
    required String email,
    required String password,
  }) async {
    final fb = _require();
    try {
      final cred = await fb.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = cred.user!;
      await _ensureProfile(user);
      final session = await _buildSession(user);
      _session = session;
      return AuthResponse(user: _toUser(user), session: session);
    } on fa.FirebaseAuthException catch (e) {
      throw _mapError(e);
    }
  }

  Future<AuthResponse> signInWithIdToken({
    required OAuthProvider provider,
    required String idToken,
    String? accessToken,
    String? nonce,
  }) async {
    final fb = _require();
    try {
      final credential = provider.name == 'google.com'
          ? fa.GoogleAuthProvider.credential(
              idToken: idToken,
              accessToken: accessToken,
            )
          : fa.OAuthProvider(provider.name).credential(
              idToken: idToken,
              accessToken: accessToken,
            );
      final cred = await fb.signInWithCredential(credential);
      final user = cred.user;
      if (user == null) {
        throw const AuthException('Login failed. Please try again.');
      }
      await _ensureProfile(user, fullName: user.displayName);
      final session = await _buildSession(user);
      _session = session;
      return AuthResponse(user: _toUser(user), session: session);
    } on fa.FirebaseAuthException catch (e) {
      throw _mapError(e);
    }
  }

  String? _phoneVerificationId;
  int? _phoneResendToken;

  Future<bool> sendPhoneCode(String phoneNumber) async {
    final fb = _require();
    final completer = Completer<bool>();
    try {
      await fb.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (credential) async {
          try {
            final cred = await fb.signInWithCredential(credential);
            final user = cred.user;
            if (user != null) {
              await _ensureProfile(user);
              final session = await _buildSession(user);
              _session = session;
              _emit(AuthChangeEvent.signedIn, session);
            }
            if (!completer.isCompleted) completer.complete(true);
          } catch (_) {
            if (!completer.isCompleted) completer.complete(false);
          }
        },
        verificationFailed: (e) {
          debugPrint('PhoneAuth verificationFailed: code=${e.code} message=${e.message}');
          if (!completer.isCompleted) completer.complete(false);
        },
        codeSent: (verificationId, resendToken) {
          _phoneVerificationId = verificationId;
          _phoneResendToken = resendToken;
          if (!completer.isCompleted) completer.complete(true);
        },
        codeAutoRetrievalTimeout: (verificationId) {
          _phoneVerificationId = verificationId;
        },
      );
    } on fa.FirebaseAuthException catch (_) {
      if (!completer.isCompleted) completer.complete(false);
    } catch (_) {
      if (!completer.isCompleted) completer.complete(false);
    }
    return completer.future;
  }

  Future<bool> verifyPhoneCode(String smsCode) async {
    final fb = _require();
    final verificationId = _phoneVerificationId;
    if (verificationId == null) return false;
    try {
      final credential = fa.PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      );
      final cred = await fb.signInWithCredential(credential);
      final user = cred.user;
      if (user == null) return false;
      await _ensureProfile(user);
      final session = await _buildSession(user);
      _session = session;
      _emit(AuthChangeEvent.signedIn, session);
      return true;
    } on fa.FirebaseAuthException catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> signOut() async {
    final fb = _fb;
    if (fb == null) return;
    try {
      await fb.signOut();
    } on fa.FirebaseAuthException catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> resetPasswordForEmail(String email, {String? redirectTo}) async {
    final fb = _require();
    try {
      await fb.sendPasswordResetEmail(
        email: email,
        actionCodeSettings: fa.ActionCodeSettings(
          url: 'https://infinity-store-org.firebaseapp.com/reset-password',
          handleCodeInApp: true,
          androidPackageName: 'com.infinitystore.app',
          androidInstallApp: false,
        ),
      );
    } on fa.FirebaseAuthException catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> updateUser(UserAttributes attributes) async {
    final fb = _require();
    final user = fb.currentUser;
    if (user == null) {
      throw const AuthException('Not signed in');
    }
    try {
      if (attributes.password != null) {
        await user.updatePassword(attributes.password!);
      }
      if (attributes.email != null) {
        await user.verifyBeforeUpdateEmail(attributes.email!);
      }
      final data = attributes.data;
      if (data != null && data.isNotEmpty) {
        await _client.db.collection('profiles').doc(user.uid).set(
          Map<String, dynamic>.from(data),
          SetOptions(merge: true),
        );
      }
    } on fa.FirebaseAuthException catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> recoverSession(String json) async {
    final fb = _fb;
    if (fb == null) return;
    // Phone login returns a Firebase custom token from the server.
    try {
      final decoded = jsonDecode(json);
      if (decoded is Map) {
        final custom = decoded['custom_token'] ?? decoded['token'];
        if (custom is String && custom.isNotEmpty) {
          await fb.signInWithCustomToken(custom);
        }
      }
    } catch (_) {
      // Older stored session JSON: Firebase keeps its own session on disk.
    }
    final user = fb.currentUser;
    if (user != null) {
      _session = await _buildSession(user);
    }
  }

  Future<void> refreshSession() async {
    final fb = _fb;
    if (fb == null) return;
    final user = fb.currentUser;
    if (user == null) return;
    try {
      await user.getIdToken(true);
      _session = await _buildSession(user);
    } on fa.FirebaseAuthException catch (e) {
      throw _mapError(e);
    } catch (e) {
      throw AuthRetryableFetchException('$e');
    }
  }

  Future<UrlResponse> getSessionFromUrl(Uri uri) async {
    final params = uri.queryParameters;
    final type = (params['type'] ?? params['mode'] ?? '').toLowerCase();
    final isRecovery =
        type.contains('recovery') ||
        type.contains('reset') ||
        params.containsKey('oobcode');
    return UrlResponse(redirectType: isRecovery ? 'recovery' : null);
  }

  void startAutoRefresh() {}

  void stopAutoRefresh() {}

  Future<void> dispose() async {
    await _tokenSub?.cancel();
    await _states.close();
  }
}

// ---------------------------------------------------------------------------
// Storage (Firebase Storage)
// ---------------------------------------------------------------------------

class CompatStorage {
  final FirebaseCompatClient _client;
  CompatStorage(this._client);

  CompatBucket from(String bucket) => CompatBucket(_client, bucket);
}

class CompatBucket {
  final String bucket;
  CompatBucket(FirebaseCompatClient client, this.bucket);

  fs.FirebaseStorage get _storage =>
      fs.FirebaseStorage.instanceFor(bucket: kFirebaseStorageBucket);

  String _objectPath(String path) {
    final clean = path.replaceAll(RegExp(r'^/+'), '');
    return '$bucket/$clean';
  }

  fs.Reference _ref(String path) => _storage.ref(_objectPath(path));

  Future<String> uploadBinary(
    String path,
    Uint8List bytes, {
    FileOptions? fileOptions,
  }) async {
    try {
      await _ref(path).putData(
        bytes,
        fs.SettableMetadata(
          contentType: fileOptions?.contentType,
          cacheControl: fileOptions?.cacheControl,
        ),
      );
      return path;
    } on fs.FirebaseException catch (e) {
      throw PostgrestException(e.message ?? 'Upload failed', code: e.code);
    }
  }

  Future<String> upload(
    String path,
    File file, {
    FileOptions? fileOptions,
  }) async => uploadBinary(
    path,
    await file.readAsBytes(),
    fileOptions: fileOptions,
  );

  String getPublicUrl(String path) {
    final encoded = Uri.encodeComponent(_objectPath(path));
    return 'https://firebasestorage.googleapis.com/v0/b/$kFirebaseStorageBucket/o/$encoded?alt=media';
  }

  Future<String> createSignedUrl(String path, int expiresIn) async {
    try {
      return await _ref(path).getDownloadURL();
    } on fs.FirebaseException catch (e) {
      throw PostgrestException(e.message ?? 'Could not create link', code: e.code);
    }
  }

  Future<void> remove(List<String> paths) async {
    for (final path in paths) {
      await _ref(path).delete();
    }
  }
}

// ---------------------------------------------------------------------------
// Cloud Functions (callables)
// ---------------------------------------------------------------------------

class CompatFunctions {
  CompatFunctions(FirebaseCompatClient client);

  Future<FunctionResponse> invoke(
    String name, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
  }) async {
    if (Firebase.apps.isEmpty) {
      throw const FunctionException(
        status: 503,
        message: 'Firebase is not initialized',
      );
    }
    final functions = cf.FirebaseFunctions.instanceFor(region: kFunctionsRegion);
    try {
      final result = await functions.httpsCallable('api').call({
        'kind': 'invoke',
        'name': name,
        'body': body ?? const <String, dynamic>{},
      });
      return FunctionResponse(status: 200, data: result.data);
    } on cf.FirebaseFunctionsException catch (e) {
      throw FunctionException.fromCloud(e);
    }
  }
}

// ---------------------------------------------------------------------------
// Query builder (PostgREST-like chain over Cloud Firestore)
// ---------------------------------------------------------------------------

class _Predicate {
  final String col;
  final String op;
  final dynamic value;
  final bool negate;
  _Predicate(this.col, this.op, this.value, {this.negate = false});
}

class _OrClause {
  final String col;
  final String op;
  final dynamic value;
  _OrClause(this.col, this.op, this.value);
}

class _OrderSpec {
  final String col;
  final bool ascending;
  _OrderSpec(this.col, this.ascending);
}

class _EmbedSpec {
  final String table;
  final String alias;
  final String? hint;
  final List<String> columns;
  final List<_EmbedSpec> embeds;
  _EmbedSpec({
    required this.table,
    required this.alias,
    this.hint,
    required this.columns,
    required this.embeds,
  });
}

class _SelectSpec {
  final List<String> columns;
  final List<_EmbedSpec> embeds;
  const _SelectSpec(this.columns, this.embeds);
}

const Map<String, String> _relationFk = {
  'categories': 'category_id',
  'products': 'product_id',
  'product_variants': 'variant_id',
  'orders': 'order_id',
  'order_items': 'order_item_id',
  'profiles': 'user_id',
  'users': 'user_id',
  'stores': 'store_id',
  'sellers': 'seller_id',
  'reviews': 'review_id',
  'delivery_partners': 'delivery_id',
  'banners': 'banner_id',
  'coupons': 'coupon_id',
};

const Map<String, String> _childFk = {
  'orders': 'order_id',
  'products': 'product_id',
  'profiles': 'user_id',
  'users': 'user_id',
  'stores': 'store_id',
  'sellers': 'seller_id',
  'categories': 'category_id',
  'cart_items': 'customer_id',
  'reviews': 'product_id',
  'order_items': 'order_id',
  'product_variants': 'product_id',
  'wishlist_items': 'user_id',
  'notifications': 'user_id',
};

Set<String> _tablesWithoutCreatedAt = {
  'product_variants',
  'coupons',
  'brands',
  'beauty_deals',
  'banners',
  'platform_config',
  'delivery_tracking',
  'home_sections',
  'home_section_categories',
  'invoice_sequences',
  'image_variants',
  'listings',
  'login_rate_limits',
  'loyalty_wallets',
  'loyalty_ledger',
  'cash_deposits',
  'cod_collections',
  'cod_discrepancies',
  'campaigns',
  'carts',
  'delivery_slots',
  'delivery_slot_reservations',
  'delivery_shifts',
  'delivery_run_stops',
  'delivery_runs',
  'delivery_shift_breaks',
  'delivery_assignments',
  'delivery_partner_documents',
  'payout_requests',
  'price_alerts',
  'seller_documents',
  'settlement_ledger_entries',
  'stores',
  'sellers',
  'verified_payments',
  'wishlist_items',
  'wallet_transactions',
};

final RegExp _dateRe = RegExp(r'^\d{4}-\d{2}-\d{2}[ T]\d{2}:\d{2}:\d{2}');

DateTime? _asDate(dynamic v) {
  if (v is DateTime) return v.toUtc();
  if (v is String && v.length >= 19 && _dateRe.hasMatch(v)) {
    var text = v.replaceFirst(' ', 'T');
    text = text.replaceFirstMapped(
      RegExp(r'([+-]\d{2})$'),
      (m) => '${m[1]}:00',
    );
    return DateTime.tryParse(text)?.toUtc();
  }
  return null;
}

int _compareValues(dynamic a, dynamic b) {
  if (a is num && b is num) return a.compareTo(b);
  final ad = _asDate(a);
  final bd = _asDate(b);
  if (ad != null && bd != null) return ad.compareTo(bd);
  if (a is bool && b is bool) return (a ? 1 : 0).compareTo(b ? 1 : 0);
  return a.toString().compareTo(b.toString());
}

bool _eqValues(dynamic a, dynamic b) {
  if (a is num && b is num) return a == b;
  if (a == null || b == null) return a == null && b == null;
  return a == b;
}

bool _likeValues(dynamic raw, String pattern, bool caseInsensitive) {
  if (raw == null) return false;
  var text = raw.toString();
  var pat = pattern;
  if (caseInsensitive) {
    text = text.toLowerCase();
    pat = pat.toLowerCase();
  }
  final buffer = StringBuffer('^');
  for (final rune in pat.runes) {
    final ch = String.fromCharCode(rune);
    if (ch == '%') {
      buffer.write('.*');
    } else if (ch == '_') {
      buffer.write('.');
    } else {
      buffer.write(RegExp.escape(ch));
    }
  }
  buffer.write(r'\$');
  return RegExp(buffer.toString(), dotAll: true).hasMatch(text);
}

class CompatStreamBuilder {
  final FirebaseCompatClient _client;
  final String table;
  final List<_Predicate> _preds = [];
  final List<_OrClause> _ors = [];
  final List<_OrderSpec> _orders = [];
  final List<MapEntry<String, dynamic>> _eqs = [];
  final List<MapEntry<String, List<dynamic>>> _ins = [];
  int? _limit;

  CompatStreamBuilder(this._client, this.table);

  CompatStreamBuilder eq(String col, dynamic value) {
    _preds.add(_Predicate(col, 'eq', value));
    _eqs.add(MapEntry(col, value));
    return this;
  }

  CompatStreamBuilder neq(String col, dynamic value) {
    _preds.add(_Predicate(col, 'neq', value));
    return this;
  }

  CompatStreamBuilder isFilter(String col, dynamic value) {
    _preds.add(_Predicate(col, 'is', value));
    _eqs.add(MapEntry(col, value));
    return this;
  }

  CompatStreamBuilder inFilter(String col, List<dynamic> values) {
    _preds.add(_Predicate(col, 'in', values));
    if (values.isNotEmpty) _ins.add(MapEntry(col, List<dynamic>.of(values)));
    return this;
  }

  CompatStreamBuilder not(String col, String op, dynamic value) {
    _preds.add(_Predicate(col, op, value, negate: true));
    return this;
  }

  CompatStreamBuilder or(String filter) {
    _ors.addAll(_parseOr(filter));
    return this;
  }

  CompatStreamBuilder order(String col, {bool ascending = true}) {
    _orders.add(_OrderSpec(col, ascending));
    return this;
  }

  CompatStreamBuilder limit(int count) {
    _limit = count;
    return this;
  }

  bool _matches(Map<String, dynamic> row) {
    for (final p in _preds) {
      final ok = _evalOp(row[p.col], p.op, p.value);
      if (p.negate ? ok : !ok) return false;
    }
    if (_ors.isNotEmpty) {
      final any = _ors.any((c) => _evalOp(row[c.col], c.op, c.value));
      if (!any) return false;
    }
    return true;
  }

  List<Map<String, dynamic>> _process(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    var rows = docs.map(_rowFromDoc).toList();
    rows = rows.where(_matches).toList();
    _sortRows(rows, _orders);
    if (_limit != null && rows.length > _limit!) rows = rows.sublist(0, _limit!);
    return rows;
  }

  Stream<List<Map<String, dynamic>>> _stream() {
    final db = _client.dbOrNull;
    if (db == null) {
      return Stream.error(
        const PostgrestException('Firebase is not initialized'),
      );
    }
    final queries = _buildFirestoreQueries(db, table, _eqs, _ins);
    if (queries.length == 1) {
      return queries.first.snapshots().map((snap) => _process(snap.docs));
    }
    if (queries.isEmpty) {
      return Stream.value(const <Map<String, dynamic>>[]);
    }
    // Several chunks (large IN lists): merge them through a controller.
    final controller = StreamController<List<Map<String, dynamic>>>();
    final latest = <int, List<QueryDocumentSnapshot<Map<String, dynamic>>>>{};
    final subs = <StreamSubscription<dynamic>>[];
    void emit() {
      final merged = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
      for (final docs in latest.values) {
        for (final doc in docs) {
          merged[doc.id] = doc;
        }
      }
      if (!controller.isClosed) controller.add(_process(merged.values.toList()));
    }

    for (var i = 0; i < queries.length; i++) {
      final index = i;
      subs.add(
        queries[index].snapshots().listen(
          (snap) {
            latest[index] = snap.docs;
            emit();
          },
          onError: (Object e) {
            if (!controller.isClosed) controller.addError(e);
          },
        ),
      );
    }
    controller.onCancel = () async {
      for (final sub in subs) {
        await sub.cancel();
      }
    };
    return controller.stream;
  }

  Stream<List<Map<String, dynamic>>> get stream => _stream();

  StreamSubscription<List<Map<String, dynamic>>> listen(
    void Function(List<Map<String, dynamic>> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return _stream().listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }
}

class CompatQueryBuilder implements Future<dynamic> {
  final FirebaseCompatClient client;
  final String table;
  String _action = 'select';
  String _select = '*';
  bool _count = false;
  bool _single = false;
  bool _maybeSingle = false;
  final List<_Predicate> _preds = [];
  final List<_OrClause> _ors = [];
  final List<_OrderSpec> _orders = [];
  final List<MapEntry<String, dynamic>> _eqs = [];
  final List<MapEntry<String, List<dynamic>>> _ins = [];
  int? _limit;
  int? _offset;
  dynamic _insertPayload;
  Map<String, dynamic>? _updateValues;
  String? _onConflict;
  Future<dynamic>? _future;

  final Map<String, Future<Map<String, dynamic>?>> _docCache = {};
  final Map<String, Future<List<Map<String, dynamic>>>> _childCache = {};

  CompatQueryBuilder(this.client, this.table);

  void _invalidate() => _future = null;

  // ---- terminal / mutating methods ----------------------------------------

  CompatQueryBuilder select([String columns = '*']) {
    if (_action == 'select') {
      _select = columns;
    }
    _invalidate();
    return this;
  }

  CompatQueryBuilder count() {
    _count = true;
    _invalidate();
    return this;
  }

  CompatQueryBuilder insert(dynamic values) {
    _action = 'insert';
    _insertPayload = values;
    _invalidate();
    return this;
  }

  CompatQueryBuilder update(Map<String, dynamic> values) {
    _action = 'update';
    _updateValues = values;
    _invalidate();
    return this;
  }

  CompatQueryBuilder upsert(dynamic values, {String? onConflict}) {
    _action = 'upsert';
    _insertPayload = values;
    _onConflict = onConflict;
    _invalidate();
    return this;
  }

  CompatQueryBuilder delete() {
    _action = 'delete';
    _invalidate();
    return this;
  }

  CompatQueryBuilder single() {
    _single = true;
    _invalidate();
    return this;
  }

  CompatQueryBuilder maybeSingle() {
    _maybeSingle = true;
    _invalidate();
    return this;
  }

  CompatStreamBuilder stream({required List<String> primaryKey}) {
    final builder = CompatStreamBuilder(client, table);
    for (final p in _preds) {
      if (p.negate) {
        builder.not(p.col, p.op, p.value);
      } else {
        builder._preds.add(_Predicate(p.col, p.op, p.value));
        if (p.op == 'eq' && p.value != null) {
          builder._eqs.add(MapEntry(p.col, p.value));
        }
        if (p.op == 'in' && p.value is List) {
          builder._ins.add(MapEntry(p.col, p.value as List));
        }
        if (p.op == 'is' && p.value == null) {
          builder._eqs.add(MapEntry(p.col, null));
        }
      }
    }
    for (final o in _orders) {
      builder.order(o.col, ascending: o.ascending);
    }
    if (_limit != null) builder.limit(_limit!);
    return builder;
  }

  // ---- filters --------------------------------------------------------------

  CompatQueryBuilder eq(String col, dynamic value) {
    _preds.add(_Predicate(col, 'eq', value));
    _eqs.add(MapEntry(col, value));
    _invalidate();
    return this;
  }

  CompatQueryBuilder neq(String col, dynamic value) {
    _preds.add(_Predicate(col, 'neq', value));
    _invalidate();
    return this;
  }

  CompatQueryBuilder gte(String col, dynamic value) {
    _preds.add(_Predicate(col, 'gte', value));
    _invalidate();
    return this;
  }

  CompatQueryBuilder lte(String col, dynamic value) {
    _preds.add(_Predicate(col, 'lte', value));
    _invalidate();
    return this;
  }

  CompatQueryBuilder ilike(String col, String pattern) {
    _preds.add(_Predicate(col, 'ilike', pattern));
    _invalidate();
    return this;
  }

  CompatQueryBuilder isFilter(String col, dynamic value) {
    _preds.add(_Predicate(col, 'is', value));
    if (value == null) {
      _eqs.add(MapEntry(col, null));
    } else {
      _eqs.add(MapEntry(col, value));
    }
    _invalidate();
    return this;
  }

  CompatQueryBuilder inFilter(String col, List<dynamic> values) {
    _preds.add(_Predicate(col, 'in', values));
    if (values.isNotEmpty) _ins.add(MapEntry(col, List<dynamic>.of(values)));
    _invalidate();
    return this;
  }

  CompatQueryBuilder filter(String col, String op, dynamic value) {
    if (op == 'eq') return eq(col, value);
    if (op == 'neq') return neq(col, value);
    if (op == 'gte') return gte(col, value);
    if (op == 'lte') return lte(col, value);
    if (op == 'in') return inFilter(col, value is List ? value : [value]);
    if (op == 'is') return isFilter(col, value);
    if (op == 'ilike') return ilike(col, '$value');
    _preds.add(_Predicate(col, op, value));
    _invalidate();
    return this;
  }

  CompatQueryBuilder not(String col, String op, dynamic value) {
    _preds.add(_Predicate(col, op, value, negate: true));
    _invalidate();
    return this;
  }

  CompatQueryBuilder or(String filter) {
    _ors.addAll(_parseOr(filter));
    _invalidate();
    return this;
  }

  CompatQueryBuilder order(String col, {bool ascending = true}) {
    _orders.add(_OrderSpec(col, ascending));
    _invalidate();
    return this;
  }

  CompatQueryBuilder limit(int count) {
    _limit = count;
    _invalidate();
    return this;
  }

  CompatQueryBuilder range(int from, int to) {
    _offset = from;
    _limit = to - from + 1;
    _invalidate();
    return this;
  }

  // ---- Future implementation -------------------------------------------------

  Future<dynamic> _exec() => _future ??= _run();

  @override
  Future<R> then<R>(
    FutureOr<R> Function(dynamic value) onValue, {
    Function? onError,
  }) => _exec().then(onValue, onError: onError);

  @override
  Future<dynamic> catchError(
    Function onError, {
    bool Function(Object error)? test,
  }) => _exec().catchError(onError, test: test);

  @override
  Future<dynamic> whenComplete(FutureOr<void> Function() action) =>
      _exec().whenComplete(action);

  @override
  Future<dynamic> timeout(
    Duration timeLimit, {
    FutureOr<dynamic> Function()? onTimeout,
  }) => _exec().timeout(timeLimit, onTimeout: onTimeout);

  @override
  Stream<dynamic> asStream() => _exec().asStream();

  // ---- execution ---------------------------------------------------------------

  Future<dynamic> _run() async {
    switch (_action) {
      case 'insert':
        return _runInsert(_insertPayload);
      case 'update':
        return _runUpdate();
      case 'upsert':
        return _runUpsert(_insertPayload);
      case 'delete':
        return _runDelete();
      default:
        if (_count) return _runCount();
        return _runSelect();
    }
  }

  bool _needsMemory(String op) {
    switch (op) {
      case 'eq':
      case 'is':
      case 'in':
        return false;
      default:
        return true;
    }
  }

  Future<List<Map<String, dynamic>>> _fetchCandidates() async {
    final db = client.db;
    final safeEqs = <MapEntry<String, dynamic>>[];
    final safeIns = <MapEntry<String, List<dynamic>>>[];
    for (final p in _preds) {
      if (p.negate) continue;
      if (!_needsMemory(p.op)) {
        if ((p.op == 'eq' || p.op == 'is') && p.value != null) {
          safeEqs.add(MapEntry(p.col, p.value));
        } else if ((p.op == 'eq' || p.op == 'is') && p.value == null) {
          safeEqs.add(MapEntry(p.col, null));
        } else if (p.op == 'in' && p.value is List) {
          final list = p.value as List;
          if (list.isEmpty) return <Map<String, dynamic>>[];
          safeIns.add(MapEntry(p.col, list));
        }
      }
    }
    if (_ors.isNotEmpty) {
      // OR clauses are evaluated in memory.
    }
    final queries = _buildFirestoreQueries(db, table, safeEqs, safeIns);
    if (queries.isEmpty) return <Map<String, dynamic>>[];
    final merged = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
    for (final q in queries) {
      final snap = await q.get();
      for (final doc in snap.docs) {
        merged[doc.id] = doc;
      }
    }
    return merged.values.map(_rowFromDoc).toList();
  }

  List<Map<String, dynamic>> _applyMemoryFilters(List<Map<String, dynamic>> rows) {
    return rows.where(_matches).toList();
  }

  bool _matches(Map<String, dynamic> row) {
    for (final p in _preds) {
      final ok = _evalOp(row[p.col], p.op, p.value);
      if (p.negate ? ok : !ok) return false;
    }
    if (_ors.isNotEmpty) {
      final any = _ors.any((c) => _evalOp(row[c.col], c.op, c.value));
      if (!any) return false;
    }
    return true;
  }

  bool _onlySafeFilters() =>
      _ors.isEmpty &&
      _preds.every((p) => !p.negate && !_needsMemory(p.op));

  Future<int> _runCount() async {
    if (_onlySafeFilters()) {
      try {
        final db = client.db;
        final safeEqs = <MapEntry<String, dynamic>>[];
        final safeIns = <MapEntry<String, List<dynamic>>>[];
        for (final p in _preds) {
          if (p.op == 'eq' || p.op == 'is') {
            safeEqs.add(MapEntry(p.col, p.value));
          } else if (p.op == 'in' && p.value is List) {
            final list = p.value as List;
            if (list.isEmpty) return 0;
            safeIns.add(MapEntry(p.col, list));
          }
        }
        final queries = _buildFirestoreQueries(db, table, safeEqs, safeIns);
        var total = 0;
        for (final q in queries) {
          final agg = await q.count().get();
          total += agg.count ?? 0;
        }
        return total;
      } catch (_) {
        // Fall through to the in-memory count.
      }
    }
    final rows = _applyMemoryFilters(await _fetchCandidates());
    return rows.length;
  }

  Future<dynamic> _runSelect() async {
    var rows = _applyMemoryFilters(await _fetchCandidates());
    _sortRows(rows, _orders);
    if (_single || _maybeSingle) {
      if (rows.isEmpty) {
        if (_maybeSingle) return null;
        throw const PostgrestException(
          'JSON object requested, multiple (or no) rows returned',
          code: 'PGRST116',
          details: 'The result contains 0 rows',
        );
      }
      if (rows.length > 1) {
        throw PostgrestException(
          'JSON object requested, multiple (or no) rows returned',
          code: 'PGRST116',
          details: 'The result contains ${rows.length} rows',
        );
      }
      return _projectRow(rows.first, _parseSelect(_select), table);
    }
    if (_offset != null || _limit != null) {
      final from = _offset ?? 0;
      final to = _limit == null ? rows.length : from + _limit!;
      rows = rows.sublist(
        from.clamp(0, rows.length),
        to.clamp(0, rows.length),
      );
    }
    final spec = _parseSelect(_select);
    final out = <Map<String, dynamic>>[];
    for (final row in rows) {
      out.add(await _projectRow(row, spec, table));
    }
    return out;
  }

  Future<dynamic> _runInsert(dynamic payload) async {
    final db = client.db;
    final rows = _toRows(payload);
    final prepared = <Map<String, dynamic>>[];
    final now = DateTime.now().toUtc().toIso8601String();
    for (final raw in rows) {
      final row = _sanitizeWrite(raw);
      if (row['id'] == null || '${row['id']}'.isEmpty) {
        row['id'] = _uuid();
      }
      if (!_tablesWithoutCreatedAt.contains(table) &&
          !row.containsKey('created_at')) {
        row['created_at'] = now;
      }
      prepared.add(row);
    }
    final batch = db.batch();
    var pending = 0;
    for (final row in prepared) {
      batch.set(db.collection(table).doc('${row['id']}'), row);
      pending++;
      if (pending >= 400) {
        await batch.commit();
        pending = 0;
      }
    }
    await batch.commit();
    return prepared;
  }

  Future<dynamic> _runUpdate() async {
    final db = client.db;
    final values = _sanitizeWrite(_updateValues ?? const {});
    final rows = _applyMemoryFilters(await _fetchCandidates());
    final updated = <Map<String, dynamic>>[];
    if (rows.isEmpty) return updated;
    final batch = db.batch();
    var pending = 0;
    for (final row in rows) {
      final id = '${row['id']}';
      batch.set(db.collection(table).doc(id), values, SetOptions(merge: true));
      updated.add({...row, ...values});
      pending++;
      if (pending >= 400) {
        await batch.commit();
        pending = 0;
      }
    }
    await batch.commit();
    return updated;
  }

  Future<dynamic> _runUpsert(dynamic payload) async {
    final db = client.db;
    final rows = _toRows(payload);
    final results = <Map<String, dynamic>>[];
    for (var i = 0; i < rows.length; i++) {
      final raw = rows[i];
      final conflictCols = (_onConflict ?? '')
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      Map<String, dynamic>? existing;
      if (conflictCols.isNotEmpty) {
        final probe = CompatQueryBuilder(client, table);
        for (final col in conflictCols) {
          probe.eq(col, raw[col]);
        }
        final matches = await probe._fetchCandidates();
        if (matches.isNotEmpty) existing = matches.first;
      } else if (raw['id'] != null) {
        final snap = await db.collection(table).doc('${raw['id']}').get();
        if (snap.exists) {
          existing = {...?snap.data(), 'id': snap.id};
        }
      }
      if (existing != null) {
        final values = _sanitizeWrite(raw);
        values.remove('id');
        await db
            .collection(table)
            .doc('${existing['id']}')
            .set(values, SetOptions(merge: true));
        results.add({...existing, ...values});
      } else {
        await _runInsert({raw});
        results.add(raw);
      }
    }
    return results;
  }

  Future<dynamic> _runDelete() async {
    final db = client.db;
    final rows = _applyMemoryFilters(await _fetchCandidates());
    if (rows.isEmpty) return <Map<String, dynamic>>[];
    final batch = db.batch();
    var pending = 0;
    for (final row in rows) {
      batch.delete(db.collection(table).doc('${row['id']}'));
      pending++;
      if (pending >= 400) {
        await batch.commit();
        pending = 0;
      }
    }
    await batch.commit();
    return rows;
  }

  // ---- projections and embedded relations --------------------------------------

  Future<Map<String, dynamic>> _projectRow(
    Map<String, dynamic> row,
    _SelectSpec spec,
    String relation,
  ) async {
    final out = <String, dynamic>{};
    if (spec.columns.contains('*')) {
      out.addAll(row);
    } else {
      for (final col in spec.columns) {
        out[col] = row[col];
      }
    }
    for (final embed in spec.embeds) {
      out[embed.alias] = await _resolveEmbed(row, relation, embed);
    }
    return out;
  }

  Future<dynamic> _resolveEmbed(
    Map<String, dynamic> row,
    String baseTable,
    _EmbedSpec embed,
  ) async {
    final childSpec = _SelectSpec(embed.columns, embed.embeds);
    final fkCol = embed.hint ?? _relationFk[embed.table] ?? '${_singular(embed.table)}_id';
    final fkValue = row[fkCol];
    if (fkValue != null) {
      final doc = await _fetchDoc(embed.table, '$fkValue');
      if (doc == null) return null;
      return _projectRow(doc, childSpec, embed.table);
    }
    // One-to-many: child rows that point back at this row.
    final baseId = row['id'];
    if (baseId == null) return <Map<String, dynamic>>[];
    final childFk = _childFk[baseTable] ?? '${_singular(baseTable)}_id';
    final key = '${embed.table}|$childFk|$baseId';
    final children = await _childCache.putIfAbsent(key, () async {
      final snap = await client.db
          .collection(embed.table)
          .where(childFk, isEqualTo: baseId)
          .get();
      return snap.docs.map(_rowFromDoc).toList();
    });
    final out = <Map<String, dynamic>>[];
    for (final child in children) {
      out.add(await _projectRow(child, childSpec, embed.table));
    }
    return out;
  }

  Future<Map<String, dynamic>?> _fetchDoc(String collection, String id) {
    final key = '$collection|$id';
    return _docCache.putIfAbsent(key, () async {
      try {
        final snap = await client.db.collection(collection).doc(id).get();
        if (!snap.exists) return null;
        return _rowFromDoc(snap);
      } catch (_) {
        return null;
      }
    });
  }
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

String _singular(String table) {
  if (table.endsWith('ies')) return '${table.substring(0, table.length - 3)}y';
  if (table.endsWith('s')) return table.substring(0, table.length - 1);
  return table;
}

Map<String, dynamic> _rowFromDoc(
  DocumentSnapshot<Map<String, dynamic>> doc,
) {
  final raw = doc.data() ?? const <String, dynamic>{};
  final row = <String, dynamic>{};
  for (final entry in raw.entries) {
    row[entry.key] = _normalizeRead(entry.value);
  }
  row['id'] = row['id'] ?? doc.id;
  return row;
}

dynamic _normalizeRead(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate().toUtc().toIso8601String();
  if (value is GeoPoint) {
    return {'latitude': value.latitude, 'longitude': value.longitude};
  }
  if (value is DocumentReference) return value.path;
  if (value is Map) {
    return {
      for (final entry in value.entries)
        '${entry.key}': _normalizeRead(entry.value),
    };
  }
  if (value is List) return value.map(_normalizeRead).toList();
  return value;
}

Map<String, dynamic> _sanitizeWrite(Map<String, dynamic> raw) {
  final out = <String, dynamic>{};
  for (final entry in raw.entries) {
    out[entry.key] = _writeValue(entry.value);
  }
  return out;
}

dynamic _writeValue(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value.toUtc().toIso8601String();
  if (value is Timestamp) return value.toDate().toUtc().toIso8601String();
  if (value is Map) {
    return <String, dynamic>{
      for (final entry in value.entries) '${entry.key}': _writeValue(entry.value),
    };
  }
  if (value is Iterable) return value.map(_writeValue).toList();
  return value;
}

List<Map<String, dynamic>> _toRows(dynamic payload) {
  if (payload == null) return <Map<String, dynamic>>[];
  if (payload is Map) {
    return [Map<String, dynamic>.from(payload)];
  }
  if (payload is Iterable) {
    return [
      for (final item in payload)
        if (item is Map) Map<String, dynamic>.from(item),
    ];
  }
  return <Map<String, dynamic>>[];
}

List<Query<Map<String, dynamic>>> _buildFirestoreQueries(
  FirebaseFirestore db,
  String table,
  List<MapEntry<String, dynamic>> eqs,
  List<MapEntry<String, List<dynamic>>> ins,
) {
  Query<Map<String, dynamic>> base = db.collection(table);
  for (final eq in eqs) {
    if (eq.key == 'id') {
      base = base.where(FieldPath.documentId, isEqualTo: eq.value is String ? eq.value : '${eq.value}');
    } else {
      base = base.where(eq.key, isEqualTo: eq.value);
    }
  }
  if (ins.isEmpty) return [base];
  // Firestore allows 10 values per whereIn in the document-id field and 30
  // disjunctions in modern SDKs. Chunk by 10 to stay compatible.
  final queries = <Query<Map<String, dynamic>>>[];
  for (final entry in ins) {
    final list = entry.value;
    const chunk = 10;
    if (queries.isEmpty && ins.length == 1) {
      for (var i = 0; i < list.length; i += chunk) {
        final part = list.sublist(i, min(i + chunk, list.length));
        if (entry.key == 'id') {
          queries.add(
            base.where(
              FieldPath.documentId,
              whereIn: part.map((e) => e is String ? e : '$e').toList(),
            ),
          );
        } else {
          queries.add(base.where(entry.key, whereIn: part));
        }
      }
      return queries;
    }
  }
  if (queries.isEmpty) {
    final first = ins.first;
    final list = first.value;
    const chunk = 10;
    for (var i = 0; i < list.length; i += chunk) {
      final part = list.sublist(i, min(i + chunk, list.length));
      if (first.key == 'id') {
        queries.add(
          base.where(
            FieldPath.documentId,
            whereIn: part.map((e) => e is String ? e : '$e').toList(),
          ),
        );
      } else {
        queries.add(base.where(first.key, whereIn: part));
      }
    }
  }
  return queries;
}

bool _evalOp(dynamic value, String op, dynamic expected) {
  switch (op) {
    case 'eq':
      return _eqValues(value, expected);
    case 'neq':
      return !_eqValues(value, expected);
    case 'gt':
      return value != null && _compareValues(value, expected) > 0;
    case 'gte':
      return value != null && _compareValues(value, expected) >= 0;
    case 'lt':
      return value != null && _compareValues(value, expected) < 0;
    case 'lte':
      return value != null && _compareValues(value, expected) <= 0;
    case 'is':
      return expected == null ? value == null : _eqValues(value, expected);
    case 'in':
      return expected is List && expected.any((item) => _eqValues(value, item));
    case 'like':
      return _likeValues(value, '$expected', false);
    case 'ilike':
      return _likeValues(value, '$expected', true);
    default:
      return _eqValues(value, expected);
  }
}

void _sortRows(List<Map<String, dynamic>> rows, List<_OrderSpec> orders) {
  if (orders.isEmpty) return;
  rows.sort((a, b) {
    for (final order in orders) {
      final av = a[order.col];
      final bv = b[order.col];
      int result;
      if (av == null && bv == null) {
        result = 0;
      } else if (av == null) {
        result = order.ascending ? 1 : -1;
      } else if (bv == null) {
        result = order.ascending ? -1 : 1;
      } else {
        result = _compareValues(av, bv);
        if (!order.ascending) result = -result;
      }
      if (result != 0) return result;
    }
    return 0;
  });
}

List<_OrClause> _parseOr(String filter) {
  final parts = _splitTopLevel(filter, ',');
  final out = <_OrClause>[];
  for (final raw in parts) {
    final part = raw.trim();
    if (part.isEmpty) continue;
    final first = part.indexOf('.');
    if (first <= 0) continue;
    final second = part.indexOf('.', first + 1);
    if (second <= 0) continue;
    final col = part.substring(0, first);
    final op = part.substring(first + 1, second);
    final valuePart = part.substring(second + 1);
    out.add(_OrClause(col, op, _parseOrValue(valuePart)));
  }
  return out;
}

dynamic _parseOrValue(String raw) {
  var text = raw.trim();
  if (text.startsWith('(') && text.endsWith(')')) {
    text = text.substring(1, text.length - 1);
  }
  final lower = text.toLowerCase();
  if (lower == 'null') return null;
  if (lower == 'now()') return DateTime.now().toUtc().toIso8601String();
  if (lower == 'true') return true;
  if (lower == 'false') return false;
  if ((text.startsWith('"') && text.endsWith('"')) ||
      (text.startsWith("'") && text.endsWith("'"))) {
    return text.substring(1, text.length - 1);
  }
  final number = num.tryParse(text);
  if (number != null) return number;
  return text;
}

_SelectSpec _parseSelect(String select) {
  final text = select.trim();
  if (text.isEmpty || text == '*') {
    return const _SelectSpec(['*'], []);
  }
  // Remove whitespace outside of parentheses so line-wrapped strings work.
  final cleaned = _stripWhitespaceOutsideParens(text);
  final parts = _splitTopLevel(cleaned, ',');
  final columns = <String>[];
  final embeds = <_EmbedSpec>[];
  for (final raw in parts) {
    final part = raw.trim();
    if (part.isEmpty) continue;
    final open = part.indexOf('(');
    if (open > 0 && part.endsWith(')')) {
      var head = part.substring(0, open).trim();
      final inner = part.substring(open + 1, part.length - 1);
      String alias = head;
      if (head.contains(':')) {
        final idx = head.indexOf(':');
        alias = head.substring(0, idx).trim();
        head = head.substring(idx + 1).trim();
      }
      String? hint;
      if (head.contains('!')) {
        final idx = head.indexOf('!');
        hint = head.substring(idx + 1).trim();
        if (hint.isEmpty) hint = null;
        head = head.substring(0, idx).trim();
      }
      final nested = _parseSelect(inner);
      embeds.add(
        _EmbedSpec(
          table: head,
          alias: alias.isEmpty ? head : alias,
          hint: hint,
          columns: nested.columns,
          embeds: nested.embeds,
        ),
      );
    } else {
      columns.add(part);
    }
  }
  return _SelectSpec(columns, embeds);
}

String _stripWhitespaceOutsideParens(String text) {
  final out = StringBuffer();
  var depth = 0;
  for (final rune in text.runes) {
    final ch = String.fromCharCode(rune);
    if (ch == '(') depth++;
    if (ch == ')') depth--;
    if (depth == 0 && (ch.trim().isEmpty)) continue;
    out.write(ch);
  }
  return out.toString();
}

List<String> _splitTopLevel(String text, String separator) {
  final parts = <String>[];
  final current = StringBuffer();
  var depth = 0;
  var inQuote = false;
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (ch == '"' || ch == "'") inQuote = !inQuote;
    if (!inQuote) {
      if (ch == '(') depth++;
      if (ch == ')') depth--;
      if (ch == separator && depth == 0) {
        parts.add(current.toString());
        current.clear();
        continue;
      }
    }
    current.write(ch);
  }
  parts.add(current.toString());
  return parts;
}

final Random _random = Random.secure();

String _uuid() {
  final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
