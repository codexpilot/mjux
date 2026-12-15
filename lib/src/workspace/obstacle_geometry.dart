import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

class RowObstacle {
  const RowObstacle({required this.bounds, required this.type});

  final Rect bounds;
  final ObstacleType type;
}

enum ObstacleType { cutout, separatingHinge, buttonHitRegion }

/// All bounds are in Workspace coordinates. Only the final widget placement
/// translates sections to the containing row's local coordinates.
class ObstacleGeometry {
  const ObstacleGeometry({required this.obstacles});

  final List<RowObstacle> obstacles;

  factory ObstacleGeometry.fromFeatures({
    required List<ui.DisplayFeature> displayFeatures,
    List<Rect> buttonRegions = const [],
  }) {
    final obstacles = <RowObstacle>[];
    for (final feature in displayFeatures) {
      // A non-occluding fold is not a hardware gap.
      if (feature.bounds.isEmpty) continue;
      final type = switch (feature.type) {
        ui.DisplayFeatureType.cutout => ObstacleType.cutout,
        ui.DisplayFeatureType.hinge => ObstacleType.separatingHinge,
        _ => null,
      };
      if (type != null) {
        obstacles.add(RowObstacle(bounds: feature.bounds, type: type));
      }
    }
    return ObstacleGeometry(obstacles: obstacles).withButtons(buttonRegions);
  }

  ObstacleGeometry withButtons(Iterable<Rect> buttons) => ObstacleGeometry(
    obstacles: [
      ...obstacles,
      for (final rect in buttons)
        RowObstacle(bounds: rect, type: ObstacleType.buttonHitRegion),
    ],
  );

  /// Split only at hinges spanning a continuous region. A camera hole in
  /// one row must never change the origin of the whole panel.
  List<Rect> continuousRegions(Rect bounds) {
    var regions = [bounds];
    for (final obstacle in obstacles) {
      if (obstacle.type != ObstacleType.separatingHinge) continue;
      final next = <Rect>[];
      for (final region in regions) {
        final gap = region.intersect(obstacle.bounds);
        if (gap.isEmpty) {
          next.add(region);
        } else if (gap.height == region.height) {
          next.addAll([
            Rect.fromLTRB(region.left, region.top, gap.left, region.bottom),
            Rect.fromLTRB(gap.right, region.top, region.right, region.bottom),
          ]);
        } else if (gap.width == region.width) {
          next.addAll([
            Rect.fromLTRB(region.left, region.top, region.right, gap.top),
            Rect.fromLTRB(region.left, gap.bottom, region.right, region.bottom),
          ]);
        } else {
          next.add(region);
        }
      }
      regions = next.where((r) => !r.isEmpty).toList();
    }
    return regions;
  }

  /// Find the closest unblocked placement to the requested anchor. The
  /// closest solution on each axis is the anchor or an obstacle edge.
  Rect? fit(Rect preferred, Rect bounds) {
    if (bounds.width < preferred.width || bounds.height < preferred.height) {
      return null;
    }
    final xs = <double>{
      preferred.left,
      bounds.left,
      bounds.right - preferred.width,
    };
    final ys = <double>{
      preferred.top,
      bounds.top,
      bounds.bottom - preferred.height,
    };
    for (final obstacle in obstacles) {
      final r = obstacle.bounds;
      xs.addAll([r.left - preferred.width, r.right]);
      ys.addAll([r.top - preferred.height, r.bottom]);
    }
    Rect? result;
    var distance = double.infinity;
    for (final x in xs) {
      for (final y in ys) {
        final candidate = Offset(x, y) & preferred.size;
        if (candidate.intersect(bounds) != candidate) continue;
        final d = (candidate.topLeft - preferred.topLeft).distanceSquared;
        if (d >= distance ||
            obstacles.any((o) => o.bounds.overlaps(candidate))) {
          continue;
        }
        if (d == 0) return candidate;
        result = candidate;
        distance = d;
      }
    }
    return result;
  }

  /// Project each intersection onto the movement axis and consume their
  /// union in order. A short horizontal row remains horizontal after resizing.
  List<Rect> calculateUsableSections({
    required Rect row,
    Axis? axis,
    double minSectionWidth = 48,
  }) {
    if (row.isEmpty) return const [];
    final horizontal = axis == null
        ? row.width >= row.height
        : axis == Axis.horizontal;
    double start(Rect r) => horizontal ? r.left : r.top;
    double end(Rect r) => horizontal ? r.right : r.bottom;
    final blocked = [
      for (final obstacle in obstacles)
        if (row.overlaps(obstacle.bounds)) row.intersect(obstacle.bounds),
    ]..sort((a, b) => start(a).compareTo(start(b)));
    final gaps = <Rect>[];
    var cursor = start(row);
    void addGap(double until) {
      if (until <= cursor || until - cursor < minSectionWidth) return;
      gaps.add(
        horizontal
            ? Rect.fromLTRB(cursor, row.top, until, row.bottom)
            : Rect.fromLTRB(row.left, cursor, row.right, until),
      );
    }

    for (final block in blocked) {
      addGap(start(block));
      cursor = math.max(cursor, end(block));
    }
    addGap(end(row));
    return gaps;
  }
}
