// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for auth provider.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/address.dart';
import '../services/google_auth_service.dart';
import '../services/location_tracking_service.dart';
import '../services/push_service.dart';
import '../services/pwned_password_service.dart';
import '../services/session_store.dart';
import '../services/firebase_service.dart';

enum UserRole { customer, seller, delivery, admin }

UserRole roleFromString(String value) {
  switch (value) {
    case 'seller':
      return UserRole.seller;
    case 'delivery':
      return UserRole.delivery;
    case 'admin':
      return UserRole.admin;
    default:
      return UserRole.customer;
  }
}

class AuthProvider extends ChangeNotifier {
  String? _userId;
  String _email = '';
  String _userName = 'Guest';
  String _phone = '';
  String _address = '';
  UserRole _role = UserRole.customer;
  bool _isOnline = false;
  bool _isLoading = false;
  String? _error;
  bool _initialized = false;

  bool _isGuest = false;
  List<Address> _addresses = [];
  String? _avatarUrl;

  bool get isLoggedIn => _userId != null;
  bool get isLoading => _isLoading;
  bool get initialized => _initialized;
  bool get isGuest => _isGuest && _userId == null;

  void continueAsGuest() {
    if (_isGuest) return;
    _isGuest = true;
    notifyListeners();
  }

  String? get error => _error;
  String get userId => _userId ?? '';
  String get email => _email;
  String get userName => _userName;
  String get phone => _phone;

  String _localAddress = '';
  double? _localLat;
  double? _localLng;
  static const _localAddressKey = 'delivery_address';
  static const _localLatKey = 'delivery_address_lat';
  static const _localLngKey = 'delivery_address_lng';

  String get address => _address.isNotEmpty ? _address : _localAddress;

  double? get deliveryLat => getDefaultAddress()?.lat ?? _localLat;
  double? get deliveryLng => getDefaultAddress()?.lng ?? _localLng;

  UserRole get role => _role;
  bool get isOnline => _isOnline;
  List<Address> get addresses => List.unmodifiable(_addresses);
  String? get avatarUrl => _avatarUrl;

  bool _profileStale = false;
  bool get profileStale => _profileStale;

  final SessionStore _sessionStore = SessionStore();

  StreamSubscription<AuthState>? _authSub;

  AuthProvider() {
    _authSub = FirebaseService.client.auth.onAuthStateChange.listen(
      _onAuthStateChange,
      onError: (Object e) => debugPrint('auth state error: $e'),
    );
    _loadLocalAddress();
    _restoreSession();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  void _onAuthStateChange(AuthState state) {
    final session = state.session;
    if (session != null) {
      _persistSession(jsonEncode(session.toJson()));
    } else if (state.event == AuthChangeEvent.signedOut) {
      _clearPersistedSession();
    }
  }

  Future<void> _persistSession(String json) => _sessionStore.write(json);

  Future<void> _clearPersistedSession() => _sessionStore.clear();

  Future<void> _recoverPersistedSession() async {
    try {
      final stored = await _sessionStore.read();
      if (stored == null) return;
      await FirebaseService.client.auth.recoverSession(stored);
    } on AuthRetryableFetchException catch (e) {
      debugPrint('Session recovery deferred: $e');
    } on AuthException catch (e) {
      debugPrint('Session recovery failed: $e');
      await _clearPersistedSession();
    } catch (e) {
      debugPrint('Session recovery failed: $e');
    }
  }

  Future<void> _restoreSession() async {
    if (FirebaseService.client.auth.currentSession == null) {
      await _recoverPersistedSession();
    }
    final session = FirebaseService.client.auth.currentSession;
    if (session != null) {
      await _loadProfile(session.user.id);
    }
    _initialized = true;
    notifyListeners();
  }

  Future<void> _loadProfile(String userId) async {
    _userId = userId;
    _isGuest = false;
    _email = FirebaseService.client.auth.currentUser?.email ?? '';
    try {
      final rows = await FirebaseService.client
          .from('profiles')
          .select('full_name, phone, role, is_online, avatar_url')
          .eq('id', userId)
          .limit(1);
      if (rows.isNotEmpty) {
        final row = rows.first;
        _userName = (row['full_name'] as String?)?.trim().isNotEmpty == true
            ? row['full_name'] as String
            : _email;
        _phone = row['phone'] as String? ?? '';
        _role = roleFromString(row['role'] as String? ?? 'customer');
        _isOnline = row['is_online'] as bool? ?? false;
        _avatarUrl = row['avatar_url'] as String?;
      }

      await loadAddresses();
      _profileStale = false;
    } catch (e) {
      debugPrint('Profile load failed: $e');
      if (!_profileStale) {
        _profileStale = true;
        _scheduleProfileRetries();
      }
    }
  }

  static const _profileRetryWaits = [
    Duration(seconds: 2),
    Duration(seconds: 6),
    Duration(seconds: 15),
  ];

  void _scheduleProfileRetries() {
    for (final wait in _profileRetryWaits) {
      Future<void>.delayed(wait, _retryProfileOnce);
    }
  }

  Future<void> _retryProfileOnce() async {
    if (!_profileStale) return;
    final uid = _userId;
    if (uid == null) return;
    await _loadProfile(uid);
    if (!_profileStale) notifyListeners();
  }

  Future<void> refreshProfile() async {
    final uid = _userId;
    if (uid == null) return;
    await _loadProfile(uid);
    notifyListeners();
  }

  Future<bool> signUp({
    required String email,
    required String password,
    required String fullName,
    required String phone,
    String referralCode = '',
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final passwordStatus = await PwnedPasswordService.check(password);
      if (passwordStatus != PwnedPasswordStatus.safe) {
        _error = _passwordSafetyMessage(passwordStatus);
        _isLoading = false;
        notifyListeners();
        return false;
      }

      final res = await FirebaseService.client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'full_name': fullName, 'phone': phone},
      );
      final user = res.user;
      if (user == null) {
        _error = 'Check your email to confirm your account, then log in.';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      if (phone.isNotEmpty) {
        await FirebaseService.client
            .from('profiles')
            .update({'phone': phone})
            .eq('id', user.id);
      }

      if (referralCode.trim().isNotEmpty) {
        try {
          await FirebaseService.client.rpc(
            'apply_referral',
            params: {
              'p_new_user_id': user.id,
              'p_referral_code': referralCode.trim(),
            },
          );
        } catch (e) {
          debugPrint('apply_referral failed: $e');
        }
      }
      await _loadProfile(user.id);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('signUp failed: $e');
      _error = _friendlyError(e);
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> signIn({required String email, required String password}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await FirebaseService.client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = res.user;
      if (user == null) {
        _error = 'Login failed. Please try again.';
        _isLoading = false;
        notifyListeners();
        return false;
      }
      await _loadProfile(user.id);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('signIn failed: $e');
      _error = _friendlyError(e);
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> signInWithGoogle() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final response = await GoogleAuthService.signIn();
      if (response == null) {
        _isLoading = false;
        notifyListeners();
        return false;
      }
      final user = FirebaseService.client.auth.currentUser;
      if (user == null) {
        _error = 'Login failed. Please try again.';
        _isLoading = false;
        notifyListeners();
        return false;
      }
      await _loadProfile(user.id);
      _isLoading = false;
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      _error = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      _error = 'Google login failed. Please try again.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> sendPhoneCode({required String phone}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final trimmed = phone.trim();
      final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
      final e164 = trimmed.startsWith('+')
          ? trimmed
          : (digits.length == 10
              ? '+91$digits'
              : (digits.length > 10 ? '+$digits' : '+91$digits'));
      final ok = await FirebaseService.client.auth.sendPhoneCode(e164);
      if (!ok) {
        _error = 'Could not send the code. Please try again.';
      }
      _isLoading = false;
      notifyListeners();
      return ok;
    } catch (e) {
      debugPrint('sendPhoneCode failed: $e');
      _error = 'Could not send the code. Please try again.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> verifyPhoneCode({required String smsCode}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final ok = await FirebaseService.client.auth.verifyPhoneCode(smsCode);
      if (!ok) {
        _error = 'Invalid code. Please try again.';
        _isLoading = false;
        notifyListeners();
        return false;
      }
      final user = FirebaseService.client.auth.currentUser;
      if (user == null) {
        _error = 'Login failed. Please try again.';
        _isLoading = false;
        notifyListeners();
        return false;
      }
      await _loadProfile(user.id);
      _isLoading = false;
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      _error = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('verifyPhoneCode failed: $e');
      _error = 'Invalid code. Please try again.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<String?> sendPasswordReset(String email) async {
    try {
      await FirebaseService.client.auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: 'com.infinitystore.app://reset-password',
      );
      return null;
    } on AuthRetryableFetchException {
      return 'No internet connection. Please try again.';
    } catch (e) {
      debugPrint('Password reset failed: $e');
      final msg = e.toString().toLowerCase();
      if (msg.contains('rate limit') || msg.contains('too many')) {
        return 'Too many attempts. Please wait a minute and try again.';
      }
      return "Couldn't send the reset email. Please try again.";
    }
  }

  Future<bool> completeAuthCallback(Uri uri) async {
    final response = await FirebaseService.client.auth.getSessionFromUrl(uri);
    return response.redirectType == 'recovery';
  }

  Future<String?> updatePassword(String newPassword) async {
    try {
      final passwordStatus = await PwnedPasswordService.check(newPassword);
      if (passwordStatus != PwnedPasswordStatus.safe) {
        return _passwordSafetyMessage(passwordStatus);
      }
      await FirebaseService.client.auth.updateUser(
        UserAttributes(password: newPassword),
      );
      return null;
    } on AuthRetryableFetchException {
      return 'No internet connection. Please try again.';
    } catch (e) {
      debugPrint('Password update failed: $e');
      return "Couldn't update the password. Please try again.";
    }
  }

  String _passwordSafetyMessage(PwnedPasswordStatus status) => switch (status) {
    PwnedPasswordStatus.breached => 'This password has appeared in known data breaches. Choose a different password.',
    PwnedPasswordStatus.unavailable =>
      'Could not verify password safety. Check your connection and try again.',
    PwnedPasswordStatus.safe => '',
  };

  String _friendlyError(Object e) {
    final msg = e.toString();
    if (msg.contains('Invalid login credentials')) {
      return 'Invalid email or password.';
    }
    if (msg.contains('User already registered')) {
      return 'This email is already registered. Try logging in.';
    }
    if (msg.contains('Password should be')) {
      return 'Password must be at least 6 characters.';
    }

    if (msg.contains('Google sign-in is not set up') ||
        msg.contains("didn't return a usable sign-in token")) {
      return e is AuthException ? e.message : msg;
    }
    return 'Something went wrong. Please try again.';
  }

  Future<void> signOut() async {
    await PushService.releaseForSignOut();

    await LocationTrackingService.instance.dispose();
    try {
      await FirebaseService.client.auth.signOut();
    } catch (e) {
      debugPrint('Sign-out request failed: $e');
    }
    _userId = null;
    _isGuest = false;
    _profileStale = false;
    _email = '';
    _userName = 'Guest';
    _phone = '';
    _address = '';
    _addresses = [];
    _role = UserRole.customer;
    _isOnline = false;
    _avatarUrl = null;
    notifyListeners();
  }

  Future<bool> updateProfile({
    required String fullName,
    required String phone,
  }) async {
    if (_userId == null) return false;
    try {
      await FirebaseService.client
          .from('profiles')
          .update({'full_name': fullName, 'phone': phone})
          .eq('id', _userId!);
      _userName = fullName;
      _phone = phone;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Profile update failed: $e');
      return false;
    }
  }

  Future<bool> updateAvatar(Uint8List bytes) async {
    if (_userId == null) return false;
    try {
      final path = '$_userId/avatar.jpg';
      await FirebaseService.client.storage
          .from('avatars')
          .uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(
              upsert: true,
              contentType: 'image/jpeg',
            ),
          );
      final url = FirebaseService.client.storage
          .from('avatars')
          .getPublicUrl(path);
      final bustedUrl = '$url?t=${DateTime.now().millisecondsSinceEpoch}';
      await FirebaseService.client
          .from('profiles')
          .update({'avatar_url': bustedUrl})
          .eq('id', _userId!);
      _avatarUrl = bustedUrl;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Avatar upload failed: $e');
      return false;
    }
  }

  Future<bool> switchRole(UserRole newRole) async {
    if (_userId == null) return false;
    try {
      await FirebaseService.client
          .from('profiles')
          .update({'role': newRole.name})
          .eq('id', _userId!);
      _role = newRole;
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> becomeSeller({
    required String businessName,
    required String ownerName,
    String businessAddress = '',
    String gstNumber = '',
  }) async {
    if (_userId == null) return false;
    try {
      await FirebaseService.client.from('sellers').upsert({
        'id': _userId,
        'business_name': businessName,
        'owner_name': ownerName,
        'email': _email,
        'phone': _phone,
        if (businessAddress.trim().isNotEmpty)
          'business_address': businessAddress.trim(),
        if (gstNumber.trim().isNotEmpty) 'gst_number': gstNumber.trim(),
      });
      return await switchRole(UserRole.seller);
    } catch (e) {
      debugPrint('becomeSeller failed: $e');
      return false;
    }
  }

  Future<bool> becomeDeliveryPartner({
    required String fullName,
    required String vehicleType,
    String vehicleNumber = '',
  }) async {
    if (_userId == null) return false;
    try {
      await FirebaseService.client.from('delivery_partners').upsert({
        'id': _userId,
        'full_name': fullName,
        'email': _email,
        'phone': _phone,
        'vehicle_type': vehicleType,
        if (vehicleNumber.isNotEmpty) 'vehicle_number': vehicleNumber,
      });
      return await switchRole(UserRole.delivery);
    } catch (e) {
      debugPrint('becomeDeliveryPartner failed: $e');
      return false;
    }
  }

  Future<bool> setOnlineStatus(bool online) async {
    if (_userId == null) return false;
    _isOnline = online;
    notifyListeners();
    try {
      await FirebaseService.client
          .from('profiles')
          .update({'is_online': online})
          .eq('id', _userId!);
      await FirebaseService.client
          .from('delivery_partners')
          .update({'is_online': online})
          .eq('id', _userId!);
      return true;
    } catch (e) {
      debugPrint('setOnlineStatus failed: $e');
      _isOnline = !online;
      notifyListeners();
      return false;
    }
  }

  Future<void> _loadLocalAddress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _localAddress = prefs.getString(_localAddressKey) ?? '';
      _localLat = prefs.getDouble(_localLatKey);
      _localLng = prefs.getDouble(_localLngKey);
      notifyListeners();
    } catch (e) {
      debugPrint('Loading local address failed: $e');
    }
  }

  Future<void> setLocalAddress(
    String address, {
    double? lat,
    double? lng,
  }) async {
    _localAddress = address.trim();
    _localLat = lat;
    _localLng = lng;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_localAddressKey, _localAddress);
      if (lat != null && lng != null) {
        await prefs.setDouble(_localLatKey, lat);
        await prefs.setDouble(_localLngKey, lng);
      } else {
        await prefs.remove(_localLatKey);
        await prefs.remove(_localLngKey);
      }
    } catch (e) {
      debugPrint('Saving local address failed: $e');
    }
  }

  Future<bool> setDeliveryLocation(
    String address, {
    double? lat,
    double? lng,
    String label = 'Current location',
  }) async {
    if (_userId == null) {
      await setLocalAddress(address, lat: lat, lng: lng);
      return true;
    }
    final draft = Address(
      id: '',
      label: label,
      fullAddress: address.trim(),
      lat: lat,
      lng: lng,
      isDefault: true,
    );
    final existing = _addresses.where((a) => a.label == label).toList();
    return existing.isEmpty
        ? addAddress(draft)
        : updateAddress(existing.first.id, draft);
  }

  Future<void> loadAddresses() async {
    final uid = _userId;
    if (uid == null) return;
    try {
      final rows = await FirebaseService.client
          .from('addresses')
          .select()
          .eq('user_id', uid)
          .order('is_default', ascending: false)
          .order('created_at');
      _addresses = rows
          .map((r) => Address.fromRow(r, fullName: _userName, phone: _phone))
          .toList();
      _address = getDefaultAddress()?.fullAddress ?? '';
    } catch (e) {
      debugPrint('Loading addresses failed: $e');
    }
    notifyListeners();
  }

  Future<void> _clearDefaults(String uid) {
    return FirebaseService.client
        .from('addresses')
        .update({'is_default': false})
        .eq('user_id', uid)
        .eq('is_default', true);
  }

  Future<bool> addAddress(Address address) async {
    final uid = _userId;
    if (uid == null) return false;
    try {
      final makeDefault = address.isDefault || _addresses.isEmpty;
      if (makeDefault) await _clearDefaults(uid);
      await FirebaseService.client
          .from('addresses')
          .insert(address.copyWith(isDefault: makeDefault).toRow(uid));
      await loadAddresses();
      return true;
    } catch (e) {
      debugPrint('Adding address failed: $e');
      return false;
    }
  }

  Future<bool> updateAddress(String id, Address address) async {
    final uid = _userId;
    if (uid == null) return false;
    try {
      if (address.isDefault) await _clearDefaults(uid);
      await FirebaseService.client
          .from('addresses')
          .update(address.toRow(uid))
          .eq('id', id)
          .eq('user_id', uid);
      await loadAddresses();
      return true;
    } catch (e) {
      debugPrint('Updating address failed: $e');
      return false;
    }
  }

  Future<bool> setDefaultAddress(String id) async {
    final uid = _userId;
    if (uid == null) return false;
    try {
      await _clearDefaults(uid);
      await FirebaseService.client
          .from('addresses')
          .update({'is_default': true})
          .eq('id', id)
          .eq('user_id', uid);
      await loadAddresses();
      return true;
    } catch (e) {
      debugPrint('Setting default address failed: $e');
      return false;
    }
  }

  Future<bool> deleteAddress(String id) async {
    final uid = _userId;
    if (uid == null) return false;
    try {
      await FirebaseService.client
          .from('addresses')
          .delete()
          .eq('id', id)
          .eq('user_id', uid);
      await loadAddresses();

      if (_addresses.isNotEmpty && !_addresses.any((a) => a.isDefault)) {
        await setDefaultAddress(_addresses.first.id);
      }
      return true;
    } catch (e) {
      debugPrint('Deleting address failed: $e');
      return false;
    }
  }

  Address? getDefaultAddress() {
    if (_addresses.isEmpty) return null;
    return _addresses.firstWhere(
      (a) => a.isDefault,
      orElse: () => _addresses.first,
    );
  }

  void clearAddresses() {
    _addresses = [];
    notifyListeners();
  }
}
