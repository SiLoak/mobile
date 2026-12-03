import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';

/// A small, non-interactive OpenStreetMap view centred on one coordinate.
///
/// It lays out the standard 256px OSM tiles itself, so the app does not need
/// a map package for a single marker. Tiles that fail to load leave the soft
/// background visible and the marker in place.
class StaticOsmMap extends StatelessWidget {
  const StaticOsmMap({
    super.key,
    required this.latitude,
    required this.longitude,
    this.zoom = 16,
    this.height = 200,
  });

  final double latitude;
  final double longitude;
  final int zoom;
  final double height;

  static const _tileSize = 256.0;
  static const _tileHeaders = {'User-Agent': 'SiLoakMobile/1.0 (tugas kelompok PBP)'};

  /// Position of the coordinate in tile units at [zoom] (Web Mercator).
  static Offset tilePosition(double latitude, double longitude, int zoom) {
    final n = math.pow(2, zoom).toDouble();
    final lat = latitude.clamp(-85.05112878, 85.05112878) * math.pi / 180;
    final x = (longitude + 180) / 360 * n;
    final y = (1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) / 2 * n;
    return Offset(x, y);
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
            final center = tilePosition(latitude, longitude, zoom) * _tileSize;
            final left = center.dx - width / 2;
            final top = center.dy - height / 2;
            final maxIndex = math.pow(2, zoom).toInt();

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
                      'https://tile.openstreetmap.org/$zoom/$wrappedX/$ty.png',
                      headers: _tileHeaders,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                );
              }
            }

            return Stack(
              children: [
                const Positioned.fill(
                  child: ColoredBox(color: AppColors.container),
                ),
                ...tiles,
                Positioned(
                  left: width / 2 - 18,
                  top: height / 2 - 36,
                  child: const Icon(
                    Icons.location_on,
                    size: 36,
                    color: AppColors.blue,
                    shadows: [Shadow(color: Colors.black26, blurRadius: 4)],
                  ),
                ),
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
}
