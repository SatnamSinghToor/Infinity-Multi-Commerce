// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Automated tests for delivery in app navigate test.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  test('the screen draws the same OpenStreetMap tiles as order tracking', () {
    final navigate = read('lib/screens/delivery/delivery_navigate_screen.dart');
    final tracking = read('lib/screens/order_tracking_screen.dart');
    const tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
    expect(navigate, contains(tileUrl));
    expect(tracking, contains(tileUrl));
  });

  test('it draws the road route, with a straight line only as a fallback', () {
    final src = read('lib/screens/delivery/delivery_navigate_screen.dart');
    expect(src, contains('PolylineLayer'));
    expect(src, contains('RouteService.fetch('));
    expect(src, contains('_route?.points ??'));
    expect(src, contains('Geolocator.distanceBetween('));
    final service = read('lib/services/route_service.dart');
    expect(service, contains('router.project-osrm.org'));
  });

  test('turn-by-turn is one tap away in Google Maps', () {
    final src = read('lib/screens/delivery/delivery_navigate_screen.dart');
    expect(src, contains('LaunchActions.directions('));
    expect(read('lib/utils/launch_actions.dart'), contains("'/maps/dir/'"));
  });

  test('the run list opens the in-app screen, not an external maps app', () {
    final src = read('lib/screens/delivery/delivery_orders_screen.dart');
    expect(src, contains('DeliveryNavigateScreen('));
    expect(src, isNot(contains('LaunchActions.navigateTo')));

    expect(src, contains('LaunchActions.call('));
  });

  test('missing coordinates say so instead of opening a blank map', () {
    final src = read('lib/screens/delivery/delivery_orders_screen.dart');
    expect(src, contains('if (lat == null || lng == null) {'));
    expect(src, contains('deliveryOrdersNavigateFailed'));
  });
}
