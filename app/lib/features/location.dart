import 'dart:async';
import 'package:geolocator/geolocator.dart';
import '../models/geo.dart';

enum LocationIssue {
  disabled('Location is off. Enable it or browse the sample area.'),
  denied('Location denied. You can still browse the map.'),
  blocked('Location is blocked. Allow approximate location in app settings.'),
  timeout('Location timed out. Try again or browse the sample area.'),
  unavailable('Location is unavailable. Try again later.');

  const LocationIssue(this.message);
  final String message;
}

class LocationService {
  LocationService({GeolocatorPlatform? client})
    : _client = client ?? GeolocatorPlatform.instance;
  final GeolocatorPlatform _client;
  Future<Area> locate() async {
    try {
      if (!await _client.isLocationServiceEnabled()) {
        throw LocationIssue.disabled;
      }
      var permission = await _client.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await _client.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        throw LocationIssue.blocked;
      }
      if (permission == LocationPermission.denied) throw LocationIssue.denied;
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        throw LocationIssue.unavailable;
      }
      const limit = Duration(seconds: 18);
      final p = await _client
          .getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.low,
              timeLimit: limit,
            ),
          )
          .timeout(limit);
      return Area.fromDegrees(p.latitude, p.longitude);
    } on LocationIssue {
      rethrow;
    } on LocationServiceDisabledException {
      throw LocationIssue.disabled;
    } on TimeoutException {
      throw LocationIssue.timeout;
    } on PermissionDeniedException {
      throw LocationIssue.denied;
    } catch (_) {
      throw LocationIssue.unavailable;
    }
  }

  Future<bool> settings(LocationIssue issue) => issue == LocationIssue.disabled
      ? _client.openLocationSettings()
      : _client.openAppSettings();
}
