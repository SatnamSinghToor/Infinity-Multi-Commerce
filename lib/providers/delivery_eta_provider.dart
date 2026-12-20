// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for delivery eta provider.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../services/supabase_service.dart';

enum DeliveryStatus { noLocation, noStore, outOfRange, ok }

class _StorePoint {
  final String ownerId;
  final String name;
  final double lat;
  final double lng;
  final double radiusKm;
  final bool approved;

  const _StorePoint({
    required this.ownerId,
    required this.name,
    required this.lat,
    required this.lng,
    required this.radiusKm,
    required this.approved,
  });
}

class DeliveryEtaProvider extends ChangeNotifier {
  static const packingMinutes = 8;

  static const _kmPerHour = 22.0;

  static const _roadFactor = 1.3;

  List<_StorePoint> _stores = [];
  double? _lat;
  double? _lng;
  Set<String> _sellersWithProducts = {};

  DeliveryStatus _status = DeliveryStatus.noLocation;
  int? _minutes;
  double? _distanceKm;
  String? _storeName;

  DeliveryEtaProvider() {
    load();
  }

  DeliveryStatus get status => _status;

  int? get minutes => _minutes;

  double? get distanceKm => _distanceKm;

  String? get storeName => _storeName;

  String sellerEstimateLabel(String sellerId) {
    if (_lat == null || _lng == null) return 'Add a delivery location for ETA';
    final stores = _stores
        .where(
          (s) =>
              s.ownerId == sellerId &&
              (s.approved || _sellersWithProducts.contains(sellerId)),
        )
        .toList();
    if (stores.isEmpty) return 'Store delivery is not available';
    stores.sort(
      (a, b) => _haversineKm(
        _lat!,
        _lng!,
        a.lat,
        a.lng,
      ).compareTo(_haversineKm(_lat!, _lng!, b.lat, b.lng)),
    );
    final store = stores.first;
    final distance = _haversineKm(_lat!, _lng!, store.lat, store.lng);
    if (store.radiusKm > 0 && distance > store.radiusKm) {
      return '${store.name}: outside delivery area';
    }
    final ride = distance * _roadFactor / _kmPerHour * 60;
    final minutes = math.max(10, (packingMinutes + ride).ceil());
    return '${store.name}: about $minutes min';
  }

  String? get label => _status == DeliveryStatus.ok && _minutes != null
      ? '$_minutes ${_minutes == 1 ? 'minute' : 'minutes'}'
      : null;

  String? get distanceLabel {
    final d = _distanceKm;
    if (d == null) return null;
    return d < 1
        ? '${(d * 1000).round()} m away'
        : '${d.toStringAsFixed(1)} km away';
  }

  Future<void> load() async {
    try {
      final rows = await SupabaseService.client
          .from('stores')
          .select(
            'owner_id, name, lat, lng, delivery_radius_km, is_open, '
            'is_approved',
          );
      _stores = [
        for (final row in rows)
          if ((row['is_open'] as bool? ?? true) &&
              row['lat'] is num &&
              row['lng'] is num)
            _StorePoint(
              ownerId: row['owner_id'] as String? ?? '',
              name: row['name'] as String? ?? 'Store',
              lat: (row['lat'] as num).toDouble(),
              lng: (row['lng'] as num).toDouble(),
              radiusKm: (row['delivery_radius_km'] as num?)?.toDouble() ?? 0,
              approved: row['is_approved'] as bool? ?? false,
            ),
      ];
      if (_recompute()) notifyListeners();
    } catch (e) {
      debugPrint('Delivery stores load failed: $e');
    }
  }

  void setInputs({
    required double? lat,
    required double? lng,
    required Set<String> sellersWithProducts,
  }) {
    _lat = lat;
    _lng = lng;
    _sellersWithProducts = sellersWithProducts;

    if (_recompute()) Future.microtask(notifyListeners);
  }

  bool _recompute() {
    final oldStatus = _status;
    final oldMinutes = _minutes;
    final oldDistance = _distanceKm;
    final oldName = _storeName;

    _minutes = null;
    _distanceKm = null;
    _storeName = null;

    final lat = _lat;
    final lng = _lng;
    if (lat == null || lng == null) {
      _status = DeliveryStatus.noLocation;
    } else {
      final candidates = _stores
          .where((s) => s.approved || _sellersWithProducts.contains(s.ownerId))
          .toList();
      if (candidates.isEmpty) {
        _status = DeliveryStatus.noStore;
      } else {
        _StorePoint? nearest;
        var nearestKm = double.infinity;
        for (final store in candidates) {
          final km = _haversineKm(lat, lng, store.lat, store.lng);
          if (km < nearestKm) {
            nearest = store;
            nearestKm = km;
          }
        }
        _storeName = nearest!.name;
        _distanceKm = nearestKm;
        if (nearest.radiusKm > 0 && nearestKm > nearest.radiusKm) {
          _status = DeliveryStatus.outOfRange;
        } else {
          final ride = nearestKm * _roadFactor / _kmPerHour * 60;
          _minutes = math.max(10, (packingMinutes + ride).ceil());
          _status = DeliveryStatus.ok;
        }
      }
    }

    return oldStatus != _status ||
        oldMinutes != _minutes ||
        oldName != _storeName ||
        (oldDistance ?? -1) != (_distanceKm ?? -1);
  }

  static double _haversineKm(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const earthKm = 6371.0;
    double rad(double deg) => deg * math.pi / 180;
    final dLat = rad(lat2 - lat1);
    final dLng = rad(lng2 - lng1);
    final a =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(lat1)) *
            math.cos(rad(lat2)) *
            math.pow(math.sin(dLng / 2), 2);
    return earthKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }
}
