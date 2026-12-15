/// Phase 1 geometry tests for configurable workspace layout.
///
/// Tests the requirements:
/// 1. Panels always stay inside safe area
/// 2. Handle real obstacles separately
/// 3. Measure once - deduct only dock's intersection with safe area
/// 4. Placement and size - support Top dock, independent bar heights
/// 5. Controls and bars - resolve independently with platform targets
library;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/data.dart';
import 'package:jcore/jux.dart';
import 'package:mjux/src/workspace/dock_geometry.dart';
import 'package:mjux/src/workspace/dock_placement.dart';

void main() {
  group('Phase 1: Top dock placement', () {
    test('topBar enum value exists', () {
      expect(DockPlacement.values.contains(DockPlacement.topBar), isTrue);
    });

    test('390×800 dp, Top dock 50dp, title 50dp, toolbar 50dp', () {
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.topBar),
        availableSize: const Size(390, 800),
        safeInsets: EdgeInsets.zero,
        textDirection: TextDirection.ltr,
        barHeights: const BarHeights(
          dockThickness: 50,
          titleBarHeight: 50,
          toolbarHeight: 50,
        ),
      );

      expect(geometry.resolvedPlacement, DockPlacement.topBar);
      expect(geometry.surfaceBounds.width, 390);
      expect(geometry.surfaceBounds.height, 750);
      expect(geometry.surfaceBounds.top, 50); // Dock pushes surface down
      expect(geometry.bodyOrigin.dy, 150); // Top + title + toolbar = 50+50+50
    });

    test('390×800 dp, Top dock 56dp, title 60dp, toolbar 48dp', () {
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.topBar),
        availableSize: const Size(390, 800),
        safeInsets: EdgeInsets.zero,
        textDirection: TextDirection.ltr,
        barHeights: const BarHeights(
          dockThickness: 56,
          titleBarHeight: 60,
          toolbarHeight: 48,
        ),
      );

      expect(geometry.surfaceBounds.height, 744);
      expect(geometry.bodyOrigin.dy, 164); // 56+60+48
    });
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
