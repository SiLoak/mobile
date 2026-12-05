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

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return GeoPoint(latitude: position.latitude, longitude: position.longitude);
    } catch (_) {
      throw const DeviceLocationException(
        'Lokasi Anda tidak dapat ditentukan. Coba lagi di tempat terbuka.',
      );
    }
  }
}
