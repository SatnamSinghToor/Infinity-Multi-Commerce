// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for route service.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart' as ll;

class RoadRoute {
  final List<ll.LatLng> points;
  final double meters;
  final double seconds;
  final List<double> legSeconds;

  const RoadRoute(
    this.points,
    this.meters,
    this.seconds, {
    this.legSeconds = const [],
  });
}

class RouteService {
  const RouteService._();

  static const _base = 'https://router.project-osrm.org/route/v1/driving';

  static Future<RoadRoute?> fetch(ll.LatLng from, ll.LatLng to) async {
    return fetchWaypoints([from, to]);
  }

  static Future<RoadRoute?> fetchWaypoints(List<ll.LatLng> points) async {
    if (points.length < 2) return null;
    final url = Uri.parse(
      '$_base/${points.map((p) => '${p.longitude},${p.latitude}').join(';')}'
      '?overview=full&geometries=geojson&steps=false',
    );
    try {
      final response = await http.get(url).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['code'] != 'Ok') return null;
      final route = (body['routes'] as List).first as Map<String, dynamic>;
      final coords = (route['geometry']['coordinates'] as List)
          .map(
            (c) =>
                ll.LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
          )
          .toList();
      if (coords.length < 2) return null;
      return RoadRoute(
        coords,
        (route['distance'] as num).toDouble(),
        (route['duration'] as num).toDouble(),
        legSeconds: (route['legs'] as List? ?? const [])
            .map((leg) => ((leg as Map)['duration'] as num).toDouble())
            .toList(),
      );
    } catch (e) {
      debugPrint('Route lookup failed: $e');
      return null;
    }
  }
}
