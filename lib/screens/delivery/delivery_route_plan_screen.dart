// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for delivery route plan screen.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart' as ll;

import '../../services/device_location_service.dart';
import '../../services/route_service.dart';
import '../../services/firebase_service.dart';
import '../../utils/constants.dart';
import '../../widgets/gradient_app_bar.dart';
import 'delivery_navigate_screen.dart';

class DeliveryRoutePlanScreen extends StatefulWidget {
  const DeliveryRoutePlanScreen({super.key});
  @override
  State<DeliveryRoutePlanScreen> createState() =>
      _DeliveryRoutePlanScreenState();
}

class _DeliveryRoutePlanScreenState extends State<DeliveryRoutePlanScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _stops = [];
  RoadRoute? _route;

  @override
  void initState() {
    super.initState();
    _buildPlan();
  }

  double _distance(ll.LatLng a, ll.LatLng b) {
    const radius = 6371000.0;
    final dLat = (b.latitude - a.latitude) * math.pi / 180;
    final dLng = (b.longitude - a.longitude) * math.pi / 180;
    final x =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(a.latitude * math.pi / 180) *
            math.cos(b.latitude * math.pi / 180) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return radius * 2 * math.atan2(math.sqrt(x), math.sqrt(1 - x));
  }

  Future<void> _buildPlan() async {
    try {
      final position = await DeviceLocationService.current();
      final rider = ll.LatLng(position.latitude, position.longitude);
      final id = FirebaseService.client.auth.currentUser?.id;
      if (id == null) throw Exception('Sign in required');
      final orders = await FirebaseService.client
          .from('orders')
          .select(
            'id, status, seller_id, delivery_address, delivery_latitude, delivery_longitude',
          )
          .eq('delivery_id', id)
          .inFilter('status', ['ready_for_pickup', 'out_for_delivery']);
      final rows = List<Map<String, dynamic>>.from(orders);
      final sellerIds = rows
          .map((o) => o['seller_id'] as String?)
          .whereType<String>()
          .toSet();
      final stores = sellerIds.isEmpty
          ? <Map<String, dynamic>>[]
          : List<Map<String, dynamic>>.from(
              await FirebaseService.client
                  .from('stores')
                  .select('owner_id, name, lat, lng, address')
                  .inFilter('owner_id', sellerIds.toList()),
            );
      final byOwner = {for (final s in stores) s['owner_id'] as String: s};
      final candidates = <Map<String, dynamic>>[];
      for (final o in rows) {
        final ready = o['status'] == 'ready_for_pickup';
        final store = byOwner[o['seller_id']];
        final lat = ready
            ? (store?['lat'] as num?)?.toDouble()
            : (o['delivery_latitude'] as num?)?.toDouble();
        final lng = ready
            ? (store?['lng'] as num?)?.toDouble()
            : (o['delivery_longitude'] as num?)?.toDouble();
        if (lat == null || lng == null) continue;
        candidates.add({
          'id': o['id'],
          'point': ll.LatLng(lat, lng),
          'title': ready ? (store?['name'] ?? 'Pickup') : 'Customer drop-off',
          'address': ready
              ? (store == null ? null : store['address'])
              : o['delivery_address'],
          'kind': ready ? 'Pickup' : 'Drop-off',
        });
      }
      final ordered = <Map<String, dynamic>>[];
      var current = rider;
      while (candidates.isNotEmpty) {
        candidates.sort(
          (a, b) => _distance(
            current,
            a['point'] as ll.LatLng,
          ).compareTo(_distance(current, b['point'] as ll.LatLng)),
        );
        final next = candidates.removeAt(0);
        ordered.add(next);
        current = next['point'] as ll.LatLng;
      }
      final route = ordered.isEmpty
          ? null
          : await RouteService.fetchWaypoints([
              rider,
              ...ordered.map((s) => s['point'] as ll.LatLng),
            ]);
      if (route != null && route.legSeconds.length == ordered.length) {
        var cumulative = 0.0;
        for (var i = 0; i < ordered.length; i++) {
          cumulative += route.legSeconds[i];
          ordered[i]['eta_minutes'] = (cumulative / 60).ceil();
        }
        final active = <Map<String, dynamic>>[];
        for (final order in rows) {
          if (order['status'] != 'out_for_delivery') continue;
          final matching = ordered
              .where((s) => s['id'] == order['id'])
              .toList();
          final stop = matching.isEmpty ? null : matching.first;
          if (stop == null) continue;
          active.add({
            'order_id': order['id'],
            'delivery_id': id,
            'status': 'out_for_delivery',
            'latitude': rider.latitude,
            'longitude': rider.longitude,
            'eta_minutes': stop['eta_minutes'],
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          });
        }
        for (final tracking in active) {
          await FirebaseService.client
              .from('delivery_tracking')
              .upsert(tracking, onConflict: 'order_id');
        }
      }
      if (!mounted) return;
      setState(() {
        _stops = ordered;
        _route = route;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error =
            'Could not build route. Check location permission and try again.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppConstants.backgroundColor,
    appBar: GradientAppBar(
      title: const Text(
        'Optimized route',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      centerTitle: true,
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(_error!, textAlign: TextAlign.center),
            ),
          )
        : RefreshIndicator(
            onRefresh: () async {
              setState(() => _loading = true);
              await _buildPlan();
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_route != null)
                  Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.route_outlined,
                        color: AppConstants.primaryColor,
                      ),
                      title: Text(
                        '${(_route!.meters / 1000).toStringAsFixed(1)} km · ${(_route!.seconds / 60).ceil()} min',
                      ),
                      subtitle: const Text(
                        'Road estimate · stop order uses nearest next stop',
                      ),
                    ),
                  ),
                if (_stops.isEmpty)
                  const Card(
                    child: ListTile(
                      title: Text('No active stops with usable coordinates.'),
                    ),
                  ),
                for (var i = 0; i < _stops.length; i++)
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(child: Text('${i + 1}')),
                      title: Text(
                        '${_stops[i]['kind']} · ${_stops[i]['title']}',
                      ),
                      subtitle: Text(
                        (_stops[i]['address'] as String?) ??
                            'Address unavailable',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.navigation_outlined),
                        onPressed: () {
                          final p = _stops[i]['point'] as ll.LatLng;
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DeliveryNavigateScreen(
                                destLat: p.latitude,
                                destLng: p.longitude,
                                title: _stops[i]['title'] as String,
                                address: _stops[i]['address'] as String?,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
  );
}
