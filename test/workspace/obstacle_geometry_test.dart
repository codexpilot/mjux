import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mjux/src/workspace/dock_geometry.dart';
import 'package:mjux/src/workspace/dock_placement.dart';
import 'package:mjux/src/workspace/obstacle_geometry.dart';

void main() {
  group('ObstacleGeometry', () {
    test('Keyboard and home indicator reserve their shared band only once', () {
      for (final safe in [true, false]) {
        final layout = DockGeometry.calculate(
          config: const DockConfiguration(placement: DockPlacement.bottomBar),
          controlsConfig: WorkspaceControls(useSafeArea: safe),
          availableSize: const Size(390, 800),
          safeInsets: const EdgeInsets.only(bottom: 34),
          gestureInsets: const EdgeInsets.only(bottom: 16),
          keyboardInset: 300,
          textDirection: TextDirection.ltr,
        );
        expect(layout.dockBounds.bottom, 500);
        expect(layout.surfaceBounds.bottom, 450);
        expect(layout.buttons!.fab!.bottom, 434);
      }
    });

    test('Unobstructed inset space is available outside reserved gestures', () {
      final layout = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.rightRail),
        controlsConfig: const WorkspaceControls(useSafeArea: false),
        availableSize: const Size(466, 678),
        safeInsets: const EdgeInsets.only(right: 84, bottom: 34),
        gestureInsets: const EdgeInsets.only(right: 10, bottom: 8),
        textDirection: TextDirection.rtl,
      );
      expect(layout.dockBounds.right, 456);
      expect(layout.buttons!.account.right, 456);
      expect(layout.surfaceBounds, const Rect.fromLTRB(0, 0, 382, 644));
    });

    test('Each button can span rows and releases both gaps when removed', () {
      const base = ObstacleGeometry(obstacles: []);
      const rows = [
        Rect.fromLTWH(0, 0, 390, 50),
        Rect.fromLTWH(0, 50, 390, 50),
        Rect.fromLTWH(0, 100, 390, 50),
      ];
      for (final size in [44.0, 48.0, 56.0]) {
        for (final y in [50.0, 100.0]) {
          final hit = Rect.fromCenter(
            center: Offset(190, y),
            width: size,
            height: size,
          );
          final occupied = base.withButtons([hit]);
          for (final row in rows) {
            final gaps = occupied.calculateUsableSections(row: row);
            expect(gaps.length, row.overlaps(hit) ? 2 : 1);
            expect(gaps.any(hit.overlaps), isFalse);
            expect(base.calculateUsableSections(row: row), [row]);
          }
        }
      }
    });

    test('no obstacles returns entire row', () {
      final geom = ObstacleGeometry(obstacles: []);
      final row = const Rect.fromLTWH(0, 0, 400, 50);

      final sections = geom.calculateUsableSections(row: row);

      expect(sections.length, 1);
      expect(sections[0], row);
    });

    test('single left-side cutout creates two sections', () {
      final geom = ObstacleGeometry(
        obstacles: [
          const RowObstacle(
            bounds: Rect.fromLTWH(175, 0, 40, 50),
            type: ObstacleType.cutout,
          ),
        ],
      );
      final row = const Rect.fromLTWH(0, 0, 400, 50);

      final sections = geom.calculateUsableSections(row: row);

      expect(sections.length, 2);
      // Left section: 0 to 175
      expect(sections[0], const Rect.fromLTRB(0, 0, 175, 50));
      // Right section: 215 to 400
      expect(sections[1], const Rect.fromLTRB(215, 0, 400, 50));
    });

    test('centered obstacle creates two balanced sections', () {
      final geom = ObstacleGeometry(
        obstacles: [
          const RowObstacle(
            bounds: Rect.fromLTWH(190, 0, 20, 50),
            type: ObstacleType.cutout,
          ),
        ],
      );
      final row = const Rect.fromLTWH(0, 0, 400, 50);

      final sections = geom.calculateUsableSections(row: row);

      expect(sections.length, 2);
      expect(sections[0].left, 0);
      expect(sections[0].right, 190);
      expect(sections[1].left, 210);
      expect(sections[1].right, 400);
    });

    test('multiple obstacles create multiple sections', () {
      final geom = ObstacleGeometry(
        obstacles: [
          const RowObstacle(
            bounds: Rect.fromLTWH(100, 0, 30, 50),
            type: ObstacleType.cutout,
          ),
          const RowObstacle(
            bounds: Rect.fromLTWH(250, 0, 30, 50),
            type: ObstacleType.cutout,
          ),
        ],
      );
      final row = const Rect.fromLTWH(0, 0, 400, 50);

      final sections = geom.calculateUsableSections(row: row);

      expect(sections.length, 3);
      // Section 1: 0-100
      expect(sections[0], const Rect.fromLTRB(0, 0, 100, 50));
      // Section 2: 130-250
      expect(sections[1], const Rect.fromLTRB(130, 0, 250, 50));
      // Section 3: 280-400
      expect(sections[2], const Rect.fromLTRB(280, 0, 400, 50));
    });

    test('overlapping obstacles are merged', () {
      final geom = ObstacleGeometry(
        obstacles: [
          const RowObstacle(
            bounds: Rect.fromLTWH(100, 0, 50, 50),
            type: ObstacleType.cutout,
          ),
          const RowObstacle(
            bounds: Rect.fromLTWH(130, 0, 50, 50),
            type: ObstacleType.cutout,
          ),
        ],
      );
      final row = const Rect.fromLTWH(0, 0, 400, 50);

      final sections = geom.calculateUsableSections(row: row);

      // Two overlapping obstacles should be treated as one merged obstacle
      expect(sections.length, 2);
      expect(sections[0], const Rect.fromLTRB(0, 0, 100, 50));
      expect(sections[1], const Rect.fromLTRB(180, 0, 400, 50));
    });

    test('sections smaller than minimum are excluded', () {
      final geom = ObstacleGeometry(
        obstacles: [
          const RowObstacle(
            bounds: Rect.fromLTWH(10, 0, 30, 50),
            type: ObstacleType.cutout,
          ),
        ],
      );
      final row = const Rect.fromLTWH(0, 0, 400, 50);

      final sections = geom.calculateUsableSections(
        row: row,
        minSectionWidth: 48.0,
      );

      // Left section (0-10) is only 10px wide, below 48px minimum
      // Should only return right section
      expect(sections.length, 1);
      expect(sections[0], const Rect.fromLTRB(40, 0, 400, 50));
    });

    test('obstacle outside row y-range does not affect sections', () {
      final geom = ObstacleGeometry(
        obstacles: [
          const RowObstacle(
            bounds: Rect.fromLTWH(175, 100, 40, 50), // y=100-150
            type: ObstacleType.cutout,
          ),
        ],
      );
      final row = const Rect.fromLTWH(0, 0, 400, 50); // y=0-50

      final sections = geom.calculateUsableSections(row: row);

      // Obstacle doesn't intersect row, so entire row is usable
      expect(sections.length, 1);
      expect(sections[0], row);
    });

    test('fromFeatures creates obstacles from DisplayFeatures', () {
      final geom = ObstacleGeometry.fromFeatures(
        displayFeatures: [
          const ui.DisplayFeature(
            bounds: Rect.fromLTWH(175, 0, 40, 50),
            type: ui.DisplayFeatureType.cutout,
            state: ui.DisplayFeatureState.unknown,
          ),
          const ui.DisplayFeature(
            bounds: Rect.fromLTWH(300, 0, 16, 800),
            type: ui.DisplayFeatureType.hinge,
            state: ui.DisplayFeatureState.postureFlat,
          ),
        ],
      );

      expect(geom.obstacles.length, 2);
      expect(geom.obstacles[0].type, ObstacleType.cutout);
      expect(geom.obstacles[1].type, ObstacleType.separatingHinge);
    });

    test('fromFeatures includes button hit regions', () {
      final geom = ObstacleGeometry.fromFeatures(
        displayFeatures: [],
        buttonRegions: [
          const Rect.fromLTWH(0, 0, 50, 50),
          const Rect.fromLTWH(350, 0, 50, 50),
        ],
      );

      expect(geom.obstacles.length, 2);
      expect(geom.obstacles[0].type, ObstacleType.buttonHitRegion);
      expect(geom.obstacles[1].type, ObstacleType.buttonHitRegion);
    });

    test('vertical row calculates y-axis sections', () {
      final geom = ObstacleGeometry(
        obstacles: [
          const RowObstacle(
            bounds: Rect.fromLTWH(0, 200, 50, 50),
            type: ObstacleType.cutout,
          ),
        ],
      );
      final row = const Rect.fromLTWH(0, 0, 50, 600); // Vertical rail

      final sections = geom.calculateUsableSections(row: row);

      // Should split at y-axis
      expect(sections.length, 2);
      expect(sections[0], const Rect.fromLTRB(0, 0, 50, 200));
      expect(sections[1], const Rect.fromLTRB(0, 250, 50, 600));
    });
  });
}
