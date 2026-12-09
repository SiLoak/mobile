import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:siloak_mobile/features/location/domain/collection_point.dart';

class DeviceLocationException implements Exception {
  const DeviceLocationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Reads the device's current position. Pages take this interface so tests
/// can supply a fixed position.
abstract interface class DeviceLocator {
  /// The current position, asking for permission when needed. Throws
  /// [DeviceLocationException] with a message the user can act on.
  Future<GeoPoint> currentPosition();
}

class GeolocatorDeviceLocator implements DeviceLocator {
  const GeolocatorDeviceLocator();

  @override
  Future<GeoPoint> currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const DeviceLocationException(
        'Layanan lokasi (GPS) mati. Aktifkan lalu coba lagi.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const DeviceLocationException(
        'Izin lokasi ditolak. Izinkan akses lokasi untuk mencari titik terdekat.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw const DeviceLocationException(
        'Izin lokasi diblokir. Buka pengaturan aplikasi untuk mengizinkannya.',
      );
    }

    Position? position;
    try {
      position = await Geolocator.getCurrentPosition(
        locationSettings: _settings(),
      );
    } catch (_) {
      // Fall back to the last known position below.
    }
    position ??= await _lastKnownPosition();
    if (position == null) {
      throw const DeviceLocationException(
        'Lokasi Anda tidak dapat ditentukan. Coba lagi di tempat terbuka.',
      );
    }
    return GeoPoint(latitude: position.latitude, longitude: position.longitude);
  }

  /// On Android, read GPS and network providers through the platform
  /// LocationManager. Google's fused provider asks the user to turn on
  /// "Location Accuracy" and fails when they decline.
  static LocationSettings _settings() {
    const timeLimit = Duration(seconds: 15);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: timeLimit,
        forceLocationManager: true,
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.high,
      timeLimit: timeLimit,
    );
  }

  static Future<Position?> _lastKnownPosition() async {
    if (kIsWeb) return null;
    try {
      return await Geolocator.getLastKnownPosition(
        forceAndroidLocationManager: true,
      );
    } catch (_) {
      return null;
    }
  }
}
