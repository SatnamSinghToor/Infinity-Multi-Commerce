// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for push service.

import 'dart:async';

import 'package:firebase_core/firebase_core.dart' hide FirebaseService;
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../screens/notifications_screen.dart';
import 'firebase_service.dart';

class PushService {
  static GlobalKey<NavigatorState>? navigatorKey;

  static VoidCallback? onPush;

  static const _channelId = 'infinity_push';
  static const _channelName = 'Infinity updates';

  static const _loudChannelId = 'infinity_order_alert';
  static const _loudChannelName = 'New orders';

  static final _loudVibration = Int64List.fromList([
    0,
    250,
    120,
    250,
    120,
    250,
    300,
    500,
  ]);

  static final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  static final FlutterTts _tts = FlutterTts();
  static bool _localReady = false;
  static bool _ttsReady = false;
  static bool _timeZonesReady = false;
  static bool _started = false;
  static String? _token;
  static StreamSubscription<dynamic>? _authSub;

  static Future<void> start() async {
    if (_started) return;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
    } catch (_) {
      return;
    }
    _started = true;
    try {
      await _prepareLocal();
      final messaging = FirebaseMessaging.instance;

      FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);
      _token = await _tokenOrNull(messaging);
      await _registerToken();
      messaging.onTokenRefresh.listen((token) async {
        _token = token;
        await _registerToken();
      });
      FirebaseMessaging.onMessage.listen((message) async {
        await _show(message);
        onPush?.call();
      });
      FirebaseMessaging.onMessageOpenedApp.listen((_) => _openInbox());

      final initial = await messaging.getInitialMessage();
      if (initial != null) _openInbox();

      await _authSub?.cancel();
      _authSub = FirebaseService.client.auth.onAuthStateChange.listen(
        (_) => _registerToken(),
      );
    } catch (e) {
      debugPrint('push: disabled (${e.runtimeType})');
    }
  }

  static bool _permissionAsked = false;

  static Future<void> askPermission() async {
    if (!_started || _permissionAsked) return;
    _permissionAsked = true;
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      _token = await _tokenOrNull(messaging);
      await _registerToken();
    } catch (e) {
      debugPrint('push: permission request failed (${e.runtimeType})');
    }
  }

  static Future<String?> _tokenOrNull(FirebaseMessaging messaging) async {
    try {
      return await messaging.getToken();
    } catch (e) {
      debugPrint('push: no token yet (${e.runtimeType})');
      return null;
    }
  }

  static Future<void> _prepareLocal() async {
    if (_localReady) return;
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _local.initialize(
      settings: const InitializationSettings(android: android),
      onDidReceiveNotificationResponse: (_) => _openInbox(),
    );
    final androidPlugin = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: 'Order, delivery and account updates.',
        importance: Importance.max,
      ),
    );
    await androidPlugin?.createNotificationChannel(
      AndroidNotificationChannel(
        _loudChannelId,
        _loudChannelName,
        description: 'A new order comes in, or a run is assigned to you.',
        importance: Importance.max,
        sound: const RawResourceAndroidNotificationSound('order_alert'),
        enableVibration: true,
        vibrationPattern: _loudVibration,
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
    );

    await _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    await _local
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    _localReady = true;
  }

  static Future<void> scheduleReorderReminder({
    required String scheduleId,
    required String label,
    required DateTime at,
  }) async {
    try {
      await _prepareLocal();
      if (!_timeZonesReady) {
        tz_data.initializeTimeZones();
        _timeZonesReady = true;
      }
      await _local.zonedSchedule(
        id: _reorderNotificationId(scheduleId),
        title: 'Time to reorder',
        body:
            'Your $label reminder is due. Open Profile > Scheduled reorders to review it.',
        scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: 'Order, delivery and account updates.',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: 'reorder:$scheduleId',
      );
    } catch (e) {
      debugPrint('reorder reminder scheduling failed: ${e.runtimeType}');
    }
  }

  static Future<void> cancelReorderReminder(String scheduleId) async {
    try {
      await _local.cancel(id: _reorderNotificationId(scheduleId));
    } catch (e) {
      debugPrint('reorder reminder cancellation failed: ${e.runtimeType}');
    }
  }

  static int _reorderNotificationId(String scheduleId) {
    final compact = scheduleId.replaceAll('-', '');
    final prefix = compact.substring(0, compact.length.clamp(1, 7).toInt());
    final parsed = int.tryParse(prefix, radix: 16);
    if (parsed != null) return parsed;
    return scheduleId.codeUnits.fold<int>(
          0,
          (value, unit) => value * 31 + unit,
        ) &
        0x7fffffff;
  }

  static Future<void> _show(RemoteMessage message) async {
    try {
      await _prepareLocal();
    } catch (e) {
      debugPrint('push: notifications unavailable (${e.runtimeType})');
      return;
    }

    final recipient = message.data['user_id'] as String?;
    if (recipient != null && recipient.isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      if (prefs.getString(_signedInKey) != recipient) return;
    }
    final notification = message.notification;
    final data = message.data;
    final shown = _presentableText(push: notification, data: data);

    if (shown == null) return;
    final (title, body) = shown;
    final loud = data['loud'] == 'true';
    await _local.show(
      id: notification?.hashCode ?? message.messageId?.hashCode ?? 0,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: loud
            ? AndroidNotificationDetails(
                _loudChannelId,
                _loudChannelName,
                channelDescription:
                    'A new order comes in, or a run is assigned to you.',
                importance: Importance.max,
                priority: Priority.max,
                sound: const RawResourceAndroidNotificationSound('order_alert'),
                enableVibration: true,
                vibrationPattern: _loudVibration,
                audioAttributesUsage: AudioAttributesUsage.alarm,
              )
            : const AndroidNotificationDetails(
                _channelId,
                _channelName,
                channelDescription: 'Order, delivery and account updates.',
                importance: Importance.max,
                priority: Priority.high,
              ),
      ),
    );

    if (loud) await _announce(title);
  }

  static (String, String)? _presentableText({
    RemoteNotification? push,
    required Map<String, dynamic> data,
  }) {
    final loud = data['loud'] == 'true';
    final (fallbackTitle, fallbackBody) = _defaultText(
      data['type'] as String?,
      loud: loud,
      hasOrderId: data['order_id'] is String,
    );
    final title = (push?.title ?? data['title'] as String? ?? fallbackTitle)
        .trim();
    var body = (push?.body ?? data['body'] as String? ?? fallbackBody).trim();

    if (body.isEmpty) body = fallbackBody;
    if (title.isEmpty && body.isEmpty) return null;
    return (title, body);
  }

  static (String, String) _defaultText(
    String? type, {
    required bool loud,
    required bool hasOrderId,
  }) {
    switch ((type ?? '').toLowerCase()) {
      case 'order':
        return loud
            ? ('New order received', 'Open the order to accept it.')
            : ('Order update', 'Open the app to see your order details.');
      case 'delivery':
        return loud
            ? (
                'New delivery assigned',
                'Open the app to see the delivery details.',
              )
            : ('Delivery update', 'Open the app to see your delivery status.');
      case 'stock':
        return (
          'Back in stock',
          'A product on your alert list is available again.',
        );
      case 'promo':
      case 'promotion':
        return ('New offer', 'Open the app to see what is on sale.');
      case 'wallet':
        return ('Wallet update', 'Open the app to see your wallet details.');
      case 'account':
        return ('Account update', 'Open the app to see what changed.');
      default:
        return loud
            ? ('New order received', 'Open the app to accept the order.')
            : hasOrderId
            ? ('Order update', 'Open the app to see your order details.')
            : ('Infinity', 'Open the app to see the latest updates.');
    }
  }

  static Future<void> _announce(String text) async {
    try {
      if (!_ttsReady) {
        await _tts.setLanguage('en-IN');
        await _tts.setSpeechRate(0.46);
        await _tts.setVolume(1);
        await _tts.setPitch(1);
        _ttsReady = true;
      }
      await _tts.speak(text);
    } catch (e) {
      debugPrint('push: announcement failed (${e.runtimeType})');
    }
  }

  static void _openInbox() {
    final context = navigatorKey?.currentContext;
    if (context == null) return;
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
  }

  static const _signedInKey = 'push_signed_in_user';

  static Future<void> releaseForSignOut() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_signedInKey);
      final token = _token;
      if (token == null || token.isEmpty) return;
      await FirebaseService.client.rpc(
        'release_device_token',
        params: {'p_token': token},
      );
    } catch (e) {
      debugPrint('push: token release failed (${e.runtimeType})');
    }
  }

  static Future<void> _registerToken() async {
    final user = FirebaseService.client.auth.currentUser;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (user == null) {
        await prefs.remove(_signedInKey);
      } else {
        await prefs.setString(_signedInKey, user.id);
      }
    } catch (e) {
      debugPrint('push: could not remember the account (${e.runtimeType})');
    }
    final token = _token;
    if (token == null || token.isEmpty) return;
    try {
      if (user != null) {
        await FirebaseService.client.rpc(
          'claim_device_token',
          params: {'p_token': token, 'p_platform': defaultTargetPlatform.name},
        );
      }
    } catch (e) {
      debugPrint('push: token registration failed (${e.runtimeType})');
    }
  }
}

@pragma('vm:entry-point')
Future<void> _onBackgroundMessage(RemoteMessage message) =>
    PushService._show(message);
