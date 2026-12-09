import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';

/// A marker on [StaticOsmMap].
class MapMarker {
  const MapMarker({
    required this.latitude,
    required this.longitude,
    this.label,
    this.onTap,
    this.isOrigin = false,
  });

  final double latitude;
  final double longitude;

  /// Tooltip and semantics label.
  final String? label;
  final VoidCallback? onTap;

  /// Drawn as the "you are here" dot instead of a pin.
  final bool isOrigin;
}

/// A small, non-interactive OpenStreetMap view.
///
/// It lays out the standard 256px OSM tiles itself, so the app does not need
/// a map package. With one marker it centres on it at [zoom]; with several it
/// picks the closest zoom that fits them all. Tiles that fail to load leave
/// the soft background visible and the markers in place.
class StaticOsmMap extends StatelessWidget {
  StaticOsmMap({
    super.key,
    required double latitude,
    required double longitude,
    this.zoom = 16,
    this.height = 200,
  }) : markers = [MapMarker(latitude: latitude, longitude: longitude)];

  /// Fits every marker in view. [markers] must not be empty.
  const StaticOsmMap.markers({
    super.key,
    required this.markers,
    this.zoom = 16,
    this.height = 200,
  }) : assert(markers.length > 0);

  final List<MapMarker> markers;

  /// The zoom for a single marker, and the closest zoom used when fitting.
  final int zoom;
  final double height;

  static const _tileSize = 256.0;
  static const _minZoom = 3;
  static const _pinSize = 32.0;
  static const _tileHeaders = {'User-Agent': 'SiLoakMobile/1.0 (tugas kelompok PBP)'};

  /// Position of the coordinate in tile units at [zoom] (Web Mercator).
  static Offset tilePosition(double latitude, double longitude, int zoom) {
    final n = math.pow(2, zoom).toDouble();
    final lat = latitude.clamp(-85.05112878, 85.05112878) * math.pi / 180;
    final x = (longitude + 180) / 360 * n;
    final y = (1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) / 2 * n;
    return Offset(x, y);
  }

  /// The closest zoom (at most [maxZoom]) at which all [points] fit in a
  /// [width] x [height] view with room for the pins.
  static int fitZoom(
    List<({double latitude, double longitude})> points,
    double width,
    double height, {
    int maxZoom = 16,
  }) {
    if (points.length < 2) return maxZoom;
    for (var z = maxZoom; z > _minZoom; z--) {
      final pixels = [
        for (final p in points) tilePosition(p.latitude, p.longitude, z) * _tileSize,
      ];
      final spanX = pixels.map((o) => o.dx).reduce(math.max) -
          pixels.map((o) => o.dx).reduce(math.min);
      final spanY = pixels.map((o) => o.dy).reduce(math.max) -
          pixels.map((o) => o.dy).reduce(math.min);
      if (spanX <= width - _pinSize * 1.5 && spanY <= height - _pinSize * 2) {
        return z;
      }
    }
    return _minZoom;
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSpacing.radius),
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final z = fitZoom(
              [for (final m in markers) (latitude: m.latitude, longitude: m.longitude)],
              width,
              height,
              maxZoom: zoom,
            );
            final pixels = [
              for (final m in markers)
                tilePosition(m.latitude, m.longitude, z) * _tileSize,
            ];
            final minX = pixels.map((o) => o.dx).reduce(math.min);
            final maxX = pixels.map((o) => o.dx).reduce(math.max);
            final minY = pixels.map((o) => o.dy).reduce(math.min);
            final maxY = pixels.map((o) => o.dy).reduce(math.max);
            // Pins point down at their coordinate, so shift the view up a little.
            final center = Offset((minX + maxX) / 2, (minY + maxY) / 2 - _pinSize / 3);
            final left = center.dx - width / 2;
            final top = center.dy - height / 2;
            final maxIndex = math.pow(2, z).toInt();

            final tiles = <Widget>[];
            for (var ty = (top / _tileSize).floor();
                ty <= ((top + height) / _tileSize).floor();
                ty++) {
              if (ty < 0 || ty >= maxIndex) continue;
              for (var tx = (left / _tileSize).floor();
                  tx <= ((left + width) / _tileSize).floor();
                  tx++) {
                final wrappedX = ((tx % maxIndex) + maxIndex) % maxIndex;
                tiles.add(
                  Positioned(
                    left: tx * _tileSize - left,
                    top: ty * _tileSize - top,
                    width: _tileSize,
                    height: _tileSize,
                    child: Image.network(
                      'https://tile.openstreetmap.org/$z/$wrappedX/$ty.png',
                      headers: _tileHeaders,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                );
              }
            }

            // Origin first so pins draw above it.
            final order = [
              for (var i = 0; i < markers.length; i++)
                if (markers[i].isOrigin) i,
              for (var i = 0; i < markers.length; i++)
                if (!markers[i].isOrigin) i,
            ];

            return Stack(
              children: [
                const Positioned.fill(
                  child: ColoredBox(color: AppColors.container),
                ),
                ...tiles,
                for (final i in order)
                  _buildMarker(markers[i], pixels[i] - Offset(left, top)),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    color: Colors.white.withValues(alpha: 0.85),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: const Text(
                      '© OpenStreetMap contributors',
                      style: TextStyle(fontSize: 10, color: AppColors.textBody),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildMarker(MapMarker marker, Offset at) {
    if (marker.isOrigin) {
      const size = 18.0;
      return Positioned(
        left: at.dx - size / 2,
        top: at.dy - size / 2,
        child: Semantics(
          label: marker.label ?? 'Lokasi asal',
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: AppColors.navy,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
            ),
          ),
        ),
      );
    }

    Widget pin = const Icon(
      Icons.location_on,
      size: _pinSize,
      color: AppColors.blue,
      shadows: [Shadow(color: Colors.black26, blurRadius: 4)],
    );
    if (marker.onTap != null) {
      pin = GestureDetector(onTap: marker.onTap, child: pin);
    }
    if (marker.label != null) {
      pin = Tooltip(message: marker.label!, child: pin);
    }
    return Positioned(
      left: at.dx - _pinSize / 2,
      top: at.dy - _pinSize,
      child: Semantics(label: marker.label, button: marker.onTap != null, child: pin),
    );
  }
}
