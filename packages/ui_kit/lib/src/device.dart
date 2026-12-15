import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

typedef Position2 = ({double lat, double lng});

class LocationUnavailable implements Exception {
  const LocationUnavailable();
}

/// The phone's position while the app is open. Tests replace it.
final locationProvider = Provider<Future<Position2> Function()>(
  (ref) => () async {
    if (!await Geolocator.isLocationServiceEnabled()) throw const LocationUnavailable();
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      throw const LocationUnavailable();
    }
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(timeLimit: Duration(seconds: 15)),
      );
      return (lat: p.latitude, lng: p.longitude);
    } on Exception {
      throw const LocationUnavailable();
    }
  },
);

/// Opens the dialler or the maps app. Tests replace it.
final launcherProvider = Provider<Future<void> Function(Uri)>(
  (ref) => (uri) async {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  },
);

/// The local emergency number. Qatar's by default, for the default launch city.
const emergencyNumber = String.fromEnvironment('EMERGENCY_NUMBER', defaultValue: '999');

/// Straight-line distance in kilometres.
double distanceKm(Position2 a, Position2 b) {
  const rad = pi / 180;
  final h =
      pow(sin((b.lat - a.lat) * rad / 2), 2) +
      cos(a.lat * rad) * cos(b.lat * rad) * pow(sin((b.lng - a.lng) * rad / 2), 2);
  return 2 * 6371 * asin(sqrt(h));
}
