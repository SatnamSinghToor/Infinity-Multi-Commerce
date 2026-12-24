// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for location tracking service.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'firebase_service.dart';

class LocationTrackingService {
  LocationTrackingService._();
  static final LocationTrackingService instance = LocationTrackingService._();

  StreamSubscription<Position>? _positionSub;
  Set<String> _trackedOrderIds = {};
  String? _partnerId;
  bool _online = false;

  Future<bool> _ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) return false;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
  }

  Future<void> syncActiveOrders(
    String partnerId,
    Iterable<String> outForDeliveryOrderIds, {
    bool isOnline = false,
  }) async {
    _partnerId = partnerId;
    _online = isOnline;
    _trackedOrderIds = outForDeliveryOrderIds.toSet();

    if (_trackedOrderIds.isEmpty && !_online) {
      await _positionSub?.cancel();
      _positionSub = null;
      return;
    }

    if (_positionSub != null) return;
    if (!await _ensurePermission()) return;

    _positionSub = Geolocator.getPositionStream(locationSettings: _settings())
        .listen(_broadcast, onError: (_) {});

    try {
      _broadcast(await Geolocator.getCurrentPosition());
    } catch (e) {
      debugPrint('First location fix failed: $e');
    }
  }

  LocationSettings _settings() {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 15,
        intervalDuration: const Duration(seconds: 5),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Delivering an order',
          notificationText: 'Sharing your location with the customer.',
          notificationChannelName: 'Live delivery location',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 15,
    );
  }

  Future<void> _broadcast(Position position) async {
    final partnerId = _partnerId;
    if (partnerId == null) return;
    try {
      await FirebaseService.client
          .from('delivery_partners')
          .update({
            'last_lat': position.latitude,
            'last_lng': position.longitude,
            'location_updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', partnerId);
    } catch (e) {
      debugPrint('Dispatch location update failed: $e');
    }
    for (final orderId in _trackedOrderIds) {
      try {
        final values = {
          'order_id': orderId,
          'delivery_id': partnerId,
          'status': 'out_for_delivery',
          'latitude': position.latitude,
          'longitude': position.longitude,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        };
        final updated = await FirebaseService.client
            .from('delivery_tracking')
            .update(values)
            .eq('order_id', orderId)
            .select('order_id');
        if (updated.isEmpty) {
          await FirebaseService.client
              .from('delivery_tracking')
              .upsert(values, onConflict: 'order_id');
        }
      } catch (e) {
        debugPrint('Location broadcast failed: $e');
      }
    }
  }

  Future<void> dispose() async {
    await _positionSub?.cancel();
    _positionSub = null;
    _trackedOrderIds.clear();
    _partnerId = null;
    _online = false;
  }
}
