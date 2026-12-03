import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

/// Result of asking the device where it is.
sealed class LocationResult {
  const LocationResult();
}

class LocationFix extends LocationResult {
  const LocationFix({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;
}

/// The user declined; the system will ask again next time.
class LocationDenied extends LocationResult {
  const LocationDenied();
}

/// The system no longer asks; only the app's settings page can change it.
class LocationDeniedForever extends LocationResult {
  const LocationDeniedForever();
}

/// Location services are switched off for the whole device.
class LocationServiceOff extends LocationResult {
  const LocationServiceOff();
}

/// Permission is fine but no position could be obtained in time.
class LocationUnavailable extends LocationResult {
  const LocationUnavailable();
}

/// Device location. Mecraa only needs to know the district, so it asks for
/// a coarse position, only while the app is in use.
abstract class LocationService {
  /// Reads the current position. With [askPermission] the system permission
  /// dialog is shown when needed; without it a missing permission simply
  /// yields [LocationDenied].
  Future<LocationResult> currentPosition({required bool askPermission});

  Future<void> openAppSettings();

  Future<void> openLocationSettings();
}

class DeviceLocationService implements LocationService {
  const DeviceLocationService();

  static const Duration _timeout = Duration(seconds: 15);

  @override
  Future<LocationResult> currentPosition({required bool askPermission}) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const LocationServiceOff();
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && askPermission) {
      permission = await Geolocator.requestPermission();
    }
    switch (permission) {
      case LocationPermission.denied:
      case LocationPermission.unableToDetermine:
        return const LocationDenied();
      case LocationPermission.deniedForever:
        return const LocationDeniedForever();
      case LocationPermission.whileInUse:
      case LocationPermission.always:
        break;
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: _timeout,
        ),
      );
      return LocationFix(
        latitude: position.latitude,
        longitude: position.longitude,
      );
    } on TimeoutException {
      return const LocationUnavailable();
    } on LocationServiceDisabledException {
      return const LocationServiceOff();
    } on PermissionDeniedException {
      return const LocationDenied();
    }
  }

  @override
  Future<void> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
}

final locationServiceProvider = Provider<LocationService>(
  (ref) => const DeviceLocationService(),
);
