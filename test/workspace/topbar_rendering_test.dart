/// Tests for topBar dock placement rendering.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/data.dart';
import 'package:jcore/jux.dart' as jux;
import 'package:material_ui/material_ui.dart';
import 'package:mjux/src/workspace/dock_geometry.dart';
import 'package:mjux/src/workspace/dock_placement.dart';

void main() {
  group('TopBar Rendering', () {
    test('topBar placement is resolved correctly', () {
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.topBar),
        availableSize: const Size(800, 600),
        safeInsets: EdgeInsets.zero,
        textDirection: TextDirection.ltr,
        barHeights: const BarHeights(
          dockThickness: 56,
          titleBarHeight: 60,
          toolbarHeight: 48,
        ),
      );

      expect(geometry.resolvedPlacement, DockPlacement.topBar);
      expect(geometry.dockHeight, 56);
      expect(geometry.dockWidth, 0); // Full width available
      expect(geometry.surfaceBounds.top, 56); // Pushed down by dock
      expect(geometry.surfaceBounds.height, 544); // 600 - 56
    });

    test('topBar getDockBounds returns correct rectangle', () {
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.topBar),
        availableSize: const Size(800, 600),
        safeInsets: EdgeInsets.zero,
        textDirection: TextDirection.ltr,
        barHeights: const BarHeights(dockThickness: 56),
      );

      final dockBounds = geometry.getDockBounds();

      expect(dockBounds.left, 0);
      expect(dockBounds.top, 0);
      expect(dockBounds.width, 800); // Full width
      expect(dockBounds.height, 56); // Dock thickness
    });

    test('topBar with safe insets positions correctly', () {
      const safeInsets = EdgeInsets.only(top: 44, bottom: 34);
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.topBar),
        availableSize: const Size(800, 600),
        safeInsets: safeInsets,
        textDirection: TextDirection.ltr,
        barHeights: const BarHeights(dockThickness: 56),
        controlsConfig: const WorkspaceControls(useSafeArea: true),
      );

      // Dock should be at safe area top (y=44) and dock height 56
      // So dock bottom is at y=100
      // Surface starts where dock ends within safe area
      expect(geometry.surfaceBounds.top, 100); // 44 + 56
      expect(geometry.surfaceBounds.height, 466); // 600 - 44 - 34 - 56
    });

    test('topBar at window edge with safe insets', () {
      const safeInsets = EdgeInsets.only(top: 44, bottom: 34);
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.topBar),
        availableSize: const Size(800, 600),
        safeInsets: safeInsets,
        textDirection: TextDirection.ltr,
        barHeights: const BarHeights(dockThickness: 56),
        controlsConfig: const WorkspaceControls(useSafeArea: false),
      );

      // Dock at window edge (y=0), 56dp tall
      // Safe area starts at y=44
      // Dock overlaps safe area by 56 - 44 = 12dp
      // Surface starts at safe top (44) + overlap (12) = 56
      expect(geometry.surfaceBounds.top, 56);
      expect(geometry.surfaceBounds.height, 510); // 600 - 44 - 34 - 12
    });

    test('topBar with custom bar heights', () {
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.topBar),
        availableSize: const Size(800, 600),
        safeInsets: EdgeInsets.zero,
        textDirection: TextDirection.ltr,
        barHeights: const BarHeights(
          dockThickness: 60,
          titleBarHeight: 70,
          toolbarHeight: 55,
        ),
      );

      expect(geometry.dockHeight, 60);
      expect(geometry.titleBarHeight, 70);
      expect(geometry.toolbarHeight, 55);
      expect(
        geometry.bodyOrigin.dy,
        185,
      ); // 60 (dock) + 70 (title) + 55 (toolbar)
    });

    test('topBar capacity calculation is consistent', () {
      final bar = jux.WorkspaceBar(span: Numeric.from(160), minCol: 2);
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.topBar),
        availableSize: const Size(800, 600),
        safeInsets: EdgeInsets.zero,
        textDirection: TextDirection.ltr,
        barHeights: const BarHeights(dockThickness: 56),
        bar: bar,
      );

      // Surface width should be full width (800) since topBar doesn't reduce width
      expect(geometry.surfaceBounds.width, 800);

      // Capacity should use the full surface width
      final capacity = bar.capacityFor(
        800,
        horizontalInsets: 800 - geometry.surfaceBounds.width,
        sideDock: false,
      );

      expect(capacity, 5); // 800 / 160 = 5
    });
  });
}
