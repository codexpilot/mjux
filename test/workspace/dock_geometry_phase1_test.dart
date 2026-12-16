/// Phase 1 geometry tests for configurable workspace layout.
///
/// Tests the requirements:
/// 1. Panels always stay inside safe area
/// 2. Handle real obstacles separately
/// 3. Measure once - deduct only dock's intersection with safe area
/// 4. Placement and size - three physical edges, independent bar heights
/// 5. Controls and bars - resolve independently with platform targets
library;

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/data.dart';
import 'package:jcore/jux.dart';
import 'package:mjux/src/workspace/dock_geometry.dart';
import 'package:mjux/src/workspace/dock_placement.dart';

void main() {
  group('Phase 1: Top dock removed', () {
    test('topBar enum value no longer exists', () {
      // Top dock was removed per design decision 2026-12-16.
      // Historical evidence preserved in doc/evidence/2026-12-16-workspace-screenshot-evidence/
      expect(
        DockPlacement.values.any((p) => p.name == 'topBar'),
        isFalse,
        reason: 'Top dock placement is not supported in production',
      );
    });

    test('only 5 permitted placements exist', () {
      expect(DockPlacement.values.length, 5);
      expect(DockPlacement.values.contains(DockPlacement.auto), isTrue);
      expect(DockPlacement.values.contains(DockPlacement.leftRail), isTrue);
      expect(DockPlacement.values.contains(DockPlacement.rightRail), isTrue);
      expect(DockPlacement.values.contains(DockPlacement.bottomBar), isTrue);
      expect(DockPlacement.values.contains(DockPlacement.hiddenDrawer), isTrue);
    });
  });

  group('Gesture-safe controls and measured dock depth', () {
    for (final safe in [true, false]) {
      for (final placement in DockPlacement.values) {
        test('${placement.name} safe=$safe', () {
          const window = Size(412, 915);
          const insets = EdgeInsets.only(top: 78, bottom: 24);
          const gestures = EdgeInsets.fromLTRB(30, 90, 30, 32);
          final g = DockGeometry.calculate(
            config: DockConfiguration(placement: placement),
            availableSize: window,
            safeInsets: insets,
            gestureInsets: gestures,
            controlsConfig: WorkspaceControls(useSafeArea: safe),
            textDirection: TextDirection.rtl,
            targetPlatform: TargetPlatform.android,
          );
          final protected = insets.deflateRect(Offset.zero & window);
          final allowed = gestures.deflateRect(Offset.zero & window);
          expect(g.panelInsets, const EdgeInsets.only(top: 12));
          expect(g.bodyOrigin.dy, 190);
          expect(g.titleUsableSections, isNotEmpty);
          expect(g.toolbarUsableSections, isNotEmpty);
          for (final section in [
            ...g.dockUsableSections,
            ...g.titleUsableSections,
            ...g.toolbarUsableSections,
          ]) {
            expect(allowed.intersect(section), section);
          }
          final dock = g.dockBounds;
          final lane = g.dockTargetBounds;
          if (placement.isSide) {
            expect(dock.width, 80);
            expect(lane.width, 50);
            expect(g.surfaceBounds.width, protected.width - 80);
            expect(
              g.surfaceBounds.left,
              placement == DockPlacement.leftRail ? 80 : 0,
            );
          } else if (placement == DockPlacement.hiddenDrawer) {
            expect(dock, Rect.zero);
            expect(lane, Rect.zero);
            expect(g.surfaceBounds, protected);
          } else {
            expect(dock.height, 58);
            expect(lane.height, 50);
            expect(g.surfaceBounds.height, protected.height - 58);
            expect(g.surfaceBounds.width, protected.width);
          }
        });
      }
    }
  });

  group('Phase 1: Independent bar heights', () {
    test('Left dock 50dp with 60dp title and 48dp toolbar', () {
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.leftRail),
        availableSize: const Size(390, 800),
        safeInsets: EdgeInsets.zero,
        textDirection: TextDirection.ltr,
        barHeights: const BarHeights(
          dockThickness: 50,
          titleBarHeight: 60,
          toolbarHeight: 48,
        ),
      );

      expect(geometry.surfaceBounds.width, 340); // 390 - 50
      expect(geometry.surfaceBounds.height, 800);
      expect(geometry.bodyOrigin.dy, 108); // title 60 + toolbar 48
    });

    test('Left dock 72dp with 60dp title and 48dp toolbar', () {
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.leftRail),
        availableSize: const Size(390, 800),
        safeInsets: EdgeInsets.zero,
        textDirection: TextDirection.ltr,
        barHeights: const BarHeights(
          dockThickness: 72,
          titleBarHeight: 60,
          toolbarHeight: 48,
        ),
      );

      expect(geometry.surfaceBounds.width, 318); // 390 - 72
      expect(geometry.bodyOrigin.dy, 108); // Still 60 + 48
    });
  });

  group('Phase 1: Safe area intersection with dock', () {
    // iPhone Duo closed portrait: 466×678 window, 84dp right + 34dp bottom insets
    // Safe rectangle: 382×644
    const duoSize = Size(466, 678);
    const duoInsets = EdgeInsets.only(right: 84, bottom: 34);
    const dockThickness = 50.0;

    test('Right dock at safe edge - 50dp inside safe area', () {
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.rightRail),
        availableSize: duoSize,
        safeInsets: duoInsets,
        textDirection: TextDirection.ltr,
        barHeights: const BarHeights(dockThickness: dockThickness),
        controlsConfig: const WorkspaceControls(useSafeArea: true),
      );

      // Safe area is 382×644
      // Dock at safe edge takes 50dp from safe area
      expect(geometry.surfaceBounds.width, 332); // 382 - 50
      expect(geometry.surfaceBounds.height, 644);
    });

    test('Right dock at window edge - 0dp inside safe area', () {
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.rightRail),
        availableSize: duoSize,
        safeInsets: duoInsets,
        textDirection: TextDirection.ltr,
        barHeights: const BarHeights(dockThickness: dockThickness),
        controlsConfig: const WorkspaceControls(useSafeArea: false),
      );

      // Dock is in the inset strip, doesn't intersect safe area
      // Surface gets full safe area width
      expect(geometry.surfaceBounds.width, 382); // Full safe width
      expect(geometry.surfaceBounds.height, 644);
    });

    test('Bottom dock at safe edge - 50dp inside safe area', () {
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.bottomBar),
        availableSize: duoSize,
        safeInsets: duoInsets,
        textDirection: TextDirection.ltr,
        barHeights: const BarHeights(dockThickness: dockThickness),
        controlsConfig: const WorkspaceControls(useSafeArea: true),
      );

      expect(geometry.surfaceBounds.width, 382);
      expect(geometry.surfaceBounds.height, 594); // 644 - 50
    });

    test('Bottom dock at window edge - 16dp inside safe area', () {
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.bottomBar),
        availableSize: duoSize,
        safeInsets: duoInsets,
        textDirection: TextDirection.ltr,
        barHeights: const BarHeights(dockThickness: dockThickness),
        controlsConfig: const WorkspaceControls(useSafeArea: false),
      );

      // Dock 50dp tall, bottom inset 34dp
      // Dock overlaps safe area by 50-34 = 16dp
      expect(geometry.surfaceBounds.width, 382);
      expect(geometry.surfaceBounds.height, 628); // 644 - 16
    });

    test('Hidden drawer reserves no space', () {
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.hiddenDrawer),
        availableSize: duoSize,
        safeInsets: duoInsets,
        textDirection: TextDirection.ltr,
        barHeights: const BarHeights(dockThickness: dockThickness),
      );

      expect(geometry.surfaceBounds.width, 382); // Full safe width
      expect(geometry.surfaceBounds.height, 644); // Full safe height
    });
  });

  group('Phase 1: Width threshold and fallback', () {
    test('Width 375 dp blocks side dock', () {
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.leftRail),
        availableSize: const Size(375, 800),
        safeInsets: EdgeInsets.zero,
        textDirection: TextDirection.ltr,
      );

      // 375 is not > 375, should fall back to bottom
      expect(geometry.resolvedPlacement, DockPlacement.bottomBar);
    });

    test('Width 375.01 dp allows side dock', () {
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.leftRail),
        availableSize: const Size(375.01, 800),
        safeInsets: EdgeInsets.zero,
        textDirection: TextDirection.ltr,
      );

      expect(geometry.resolvedPlacement, DockPlacement.leftRail);
    });

    test('Width 599 dp with auto uses bottom', () {
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(
          placement: DockPlacement.auto,
          breakpointCompactToMedium: 600,
        ),
        availableSize: const Size(599, 800),
        safeInsets: EdgeInsets.zero,
        textDirection: TextDirection.ltr,
      );

      expect(geometry.resolvedPlacement, DockPlacement.bottomBar);
    });

    test('Width 600 dp with auto uses left rail', () {
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(
          placement: DockPlacement.auto,
          breakpointCompactToMedium: 600,
        ),
        availableSize: const Size(600, 800),
        safeInsets: EdgeInsets.zero,
        textDirection: TextDirection.ltr,
      );

      expect(geometry.resolvedPlacement, DockPlacement.leftRail);
    });
  });

  group('Phase 1: Capacity calculation consistency', () {
    test('Capacity matches measured surface width', () {
      final bar = WorkspaceBar(span: Numeric.from(160), minCol: 2);
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.leftRail),
        availableSize: const Size(390, 800),
        safeInsets: EdgeInsets.zero,
        textDirection: TextDirection.ltr,
        barHeights: const BarHeights(dockThickness: 50),
        bar: bar,
      );

      // Surface is 340dp wide (390 - 50 dock)
      // Capacity should be called with horizontalInsets = windowWidth - surfaceWidth
      final capacity = bar.capacityFor(
        390,
        horizontalInsets: 390 - geometry.surfaceBounds.width,
        sideDock: false, // Already accounted in insets
      );

      // 340dp / 160dp = 2.125, so 2 units
      expect(capacity, 2);
      expect(geometry.surfaceBounds.width, 340);
    });
  });
}
