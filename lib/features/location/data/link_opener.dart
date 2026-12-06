import 'package:url_launcher/url_launcher.dart';

/// Opens a link outside the app. Returns false when nothing could open it.
typedef LinkOpener = Future<bool> Function(Uri uri);

Future<bool> openExternalLink(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// OpenStreetMap directions to a point, from [origin] when known.
Uri directionsUri(
  double latitude,
  double longitude, {
  double? originLatitude,
  double? originLongitude,
}) {
  final start = originLatitude != null && originLongitude != null
      ? '$originLatitude,$originLongitude'
      : '';
  return Uri.https('www.openstreetmap.org', '/directions', {
    'engine': 'fossgis_osrm_car',
    'route': '$start;$latitude,$longitude',
  });
}
