/// Tests for MJUX workspace dock placement and geometry system.
library;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mjux/src/workspace/dock_geometry.dart';
import 'package:mjux/src/workspace/dock_placement.dart';
import 'package:mjux/src/workspace/navigation_destinations.dart';

void main() {
  group('DockConfiguration', () {
    test('creates with default values', () {
      const config = DockConfiguration();
      expect(config.placement, DockPlacement.auto);
      expect(config.itemPolicy, DockItemPolicy.fixedCount);
      expect(config.fixedItemCount, 3);
      expect(config.breakpointCompactToMedium, 600.0);
    });

    test('requires fixedItemCount when policy is fixedCount', () {
      expect(
        () => DockConfiguration(
          itemPolicy: DockItemPolicy.fixedCount,
          fixedItemCount: null,
        ),
        throwsAssertionError,
      );
    });

    test('allows null fixedItemCount for unlimitedScrolling', () {
      const config = DockConfiguration(
        itemPolicy: DockItemPolicy.unlimitedScrolling,
        fixedItemCount: null,
      );
      expect(config.itemPolicy, DockItemPolicy.unlimitedScrolling);
      expect(config.fixedItemCount, null);
    });

    test('copyWith preserves unchanged values', () {
      const original = DockConfiguration(
        placement: DockPlacement.leftRail,
        itemPolicy: DockItemPolicy.unlimitedScrolling,
        fixedItemCount: 5,
        breakpointCompactToMedium: 800.0,
      );

      final copy = original.copyWith(placement: DockPlacement.rightRail);
      expect(copy.placement, DockPlacement.rightRail);
      expect(copy.itemPolicy, original.itemPolicy);
      expect(copy.fixedItemCount, original.fixedItemCount);
      expect(
        copy.breakpointCompactToMedium,
        original.breakpointCompactToMedium,
      );
    });

    test('equality and hashCode', () {
      const config1 = DockConfiguration();
      const config2 = DockConfiguration();
      const config3 = DockConfiguration(placement: DockPlacement.leftRail);

      expect(config1, config2);
      expect(config1.hashCode, config2.hashCode);
      expect(config1, isNot(config3));
    });
  });

  group('DockGeometry - Left Rail', () {
    test('calculates correct dimensions', () {
      const config = DockConfiguration(placement: DockPlacement.leftRail);
      const size = Size(800, 600);
      const safeInsets = EdgeInsets.zero;

      final geometry = DockGeometry.calculate(
        config: config,
        availableSize: size,
        safeInsets: safeInsets,
        textDirection: TextDirection.ltr,
      );

      expect(geometry.resolvedPlacement, DockPlacement.leftRail);
      expect(geometry.dockWidth, 50.0);
      expect(geometry.dockHeight, 0.0);
      expect(geometry.surfaceBounds, const Rect.fromLTWH(50, 0, 750, 600));
      expect(geometry.cornerReservations, const EdgeInsets.only(right: 50));
    });

    test('accounts for safe insets', () {
      const config = DockConfiguration(placement: DockPlacement.leftRail);
      const size = Size(800, 600);
      const safeInsets = EdgeInsets.only(
        left: 20,
        top: 44,
        right: 20,
        bottom: 34,
      );

      final geometry = DockGeometry.calculate(
        config: config,
        availableSize: size,
        safeInsets: safeInsets,
        textDirection: TextDirection.ltr,
      );

      // Surface left = safeLeft (20) + dockWidth (50) = 70
      // Surface top = safeTop (44)
      // Surface width = total (800) - safeHorizontal (40) - dockWidth (50) = 710
      // Surface height = total (600) - safeVertical (78) = 522
      expect(geometry.surfaceBounds, const Rect.fromLTWH(70, 44, 710, 522));
    });

    test('getDockBounds returns correct rectangle', () {
      const config = DockConfiguration(placement: DockPlacement.leftRail);
      const size = Size(800, 600);
      const safeInsets = EdgeInsets.only(top: 44, bottom: 34);

      final geometry = DockGeometry.calculate(
        config: config,
        availableSize: size,
        safeInsets: safeInsets,
        textDirection: TextDirection.ltr,
      );

      final dockBounds = geometry.getDockBounds();
      // Dock: left=0, top=44, width=50, height=522
      expect(dockBounds, const Rect.fromLTWH(0, 44, 50, 522));
    });
  });

  group('DockGeometry - Right Rail', () {
    test('calculates correct dimensions', () {
      const config = DockConfiguration(placement: DockPlacement.rightRail);
      const size = Size(800, 600);
      const safeInsets = EdgeInsets.zero;

      final geometry = DockGeometry.calculate(
        config: config,
        availableSize: size,
        safeInsets: safeInsets,
        textDirection: TextDirection.ltr,
      );

      expect(geometry.resolvedPlacement, DockPlacement.rightRail);
      expect(geometry.dockWidth, 50.0);
      expect(geometry.dockHeight, 0.0);
      expect(geometry.surfaceBounds, const Rect.fromLTWH(0, 0, 750, 600));
      expect(geometry.cornerReservations, const EdgeInsets.only(left: 50));
    });

    test('getDockBounds returns correct rectangle', () {
      const config = DockConfiguration(placement: DockPlacement.rightRail);
      const size = Size(800, 600);
      const safeInsets = EdgeInsets.zero;

      final geometry = DockGeometry.calculate(
        config: config,
        availableSize: size,
        safeInsets: safeInsets,
        textDirection: TextDirection.ltr,
      );

      final dockBounds = geometry.getDockBounds();
      // Dock: right edge, left = 800 - 50 = 750
      expect(dockBounds, const Rect.fromLTWH(750, 0, 50, 600));
    });
  });

  group('DockGeometry - Bottom Bar', () {
    test('calculates correct dimensions', () {
      const config = DockConfiguration(placement: DockPlacement.bottomBar);
      const size = Size(800, 600);
      const safeInsets = EdgeInsets.zero;

      final geometry = DockGeometry.calculate(
        config: config,
        availableSize: size,
        safeInsets: safeInsets,
        textDirection: TextDirection.ltr,
      );

      expect(geometry.resolvedPlacement, DockPlacement.bottomBar);
      expect(geometry.dockWidth, 0.0);
      expect(geometry.dockHeight, 50.0);
      expect(geometry.surfaceBounds, const Rect.fromLTWH(0, 0, 800, 550));
      expect(
        geometry.cornerReservations,
        const EdgeInsets.symmetric(horizontal: 50),
      );
    });

    test('accounts for safe insets', () {
      const config = DockConfiguration(placement: DockPlacement.bottomBar);
      const size = Size(800, 600);
      const safeInsets = EdgeInsets.only(
        left: 20,
        top: 44,
        right: 20,
        bottom: 34,
      );

      final geometry = DockGeometry.calculate(
        config: config,
        availableSize: size,
        safeInsets: safeInsets,
        textDirection: TextDirection.ltr,
      );

      // Surface width = 800 - 40 (safeHorizontal) - 0 (dockWidth) = 760
      // Surface height = 600 - 78 (safeVertical) - 50 (dockHeight) = 472
      expect(geometry.surfaceBounds, const Rect.fromLTWH(20, 44, 760, 472));
    });

    test('getDockBounds returns correct rectangle', () {
      const config = DockConfiguration(placement: DockPlacement.bottomBar);
      const size = Size(800, 600);
      const safeInsets = EdgeInsets.only(bottom: 34);

      final geometry = DockGeometry.calculate(
        config: config,
        availableSize: size,
        safeInsets: safeInsets,
        textDirection: TextDirection.ltr,
      );

      final dockBounds = geometry.getDockBounds();
      // Dock: bottom edge, top = 600 - 50 - 34 = 516
      expect(dockBounds, const Rect.fromLTWH(0, 516, 800, 50));
    });
  });

  group('DockGeometry - Hidden Drawer', () {
    test('calculates zero dimensions', () {
      const config = DockConfiguration(placement: DockPlacement.hiddenDrawer);
      const size = Size(800, 600);
      const safeInsets = EdgeInsets.zero;

      final geometry = DockGeometry.calculate(
        config: config,
        availableSize: size,
        safeInsets: safeInsets,
        textDirection: TextDirection.ltr,
      );

      expect(geometry.resolvedPlacement, DockPlacement.hiddenDrawer);
      expect(geometry.dockWidth, 0.0);
      expect(geometry.dockHeight, 0.0);
      expect(geometry.surfaceBounds, const Rect.fromLTWH(0, 0, 800, 600));
      expect(
        geometry.cornerReservations,
        const EdgeInsets.symmetric(horizontal: 50),
      );
    });

    test('getDockBounds returns zero rect', () {
      const config = DockConfiguration(placement: DockPlacement.hiddenDrawer);
      const size = Size(800, 600);
      const safeInsets = EdgeInsets.zero;

      final geometry = DockGeometry.calculate(
        config: config,
        availableSize: size,
        safeInsets: safeInsets,
        textDirection: TextDirection.ltr,
      );

      final dockBounds = geometry.getDockBounds();
      expect(dockBounds, Rect.zero);
    });
  });

  group('DockGeometry - Auto Mode', () {
    test('resolves to bottomBar below breakpoint', () {
      const config = DockConfiguration(
        placement: DockPlacement.auto,
        breakpointCompactToMedium: 600.0,
      );
      const size = Size(500, 800); // Below 600dp
      const safeInsets = EdgeInsets.zero;

      final geometry = DockGeometry.calculate(
        config: config,
        availableSize: size,
        safeInsets: safeInsets,
        textDirection: TextDirection.ltr,
      );

      expect(geometry.resolvedPlacement, DockPlacement.bottomBar);
      expect(geometry.dockHeight, 50.0);
      expect(geometry.dockWidth, 0.0);
    });

    test('resolves to leftRail at breakpoint', () {
      const config = DockConfiguration(
        placement: DockPlacement.auto,
        breakpointCompactToMedium: 600.0,
      );
      const size = Size(600, 800); // Exactly at 600dp
      const safeInsets = EdgeInsets.zero;

      final geometry = DockGeometry.calculate(
        config: config,
        availableSize: size,
        safeInsets: safeInsets,
        textDirection: TextDirection.ltr,
      );

      expect(geometry.resolvedPlacement, DockPlacement.leftRail);
      expect(geometry.dockWidth, 50.0);
      expect(geometry.dockHeight, 0.0);
    });

    test('resolves to leftRail above breakpoint', () {
      const config = DockConfiguration(
        placement: DockPlacement.auto,
        breakpointCompactToMedium: 600.0,
      );
      const size = Size(1200, 800); // Above 600dp
      const safeInsets = EdgeInsets.zero;

      final geometry = DockGeometry.calculate(
        config: config,
        availableSize: size,
        safeInsets: safeInsets,
        textDirection: TextDirection.ltr,
      );

      expect(geometry.resolvedPlacement, DockPlacement.leftRail);
      expect(geometry.dockWidth, 50.0);
    });

    test('honors custom breakpoint', () {
      const config = DockConfiguration(
        placement: DockPlacement.auto,
        breakpointCompactToMedium: 800.0,
      );
      const size = Size(700, 600); // Between 600 and 800
      const safeInsets = EdgeInsets.zero;

      final geometry = DockGeometry.calculate(
        config: config,
        availableSize: size,
        safeInsets: safeInsets,
        textDirection: TextDirection.ltr,
      );

      // Below custom breakpoint of 800
      expect(geometry.resolvedPlacement, DockPlacement.bottomBar);
    });
  });

  group('DockGeometry - RTL Support', () {
    test('auto mode mirrors to rightRail in RTL', () {
      const config = DockConfiguration(
        placement: DockPlacement.auto,
        breakpointCompactToMedium: 600.0,
      );
      const size = Size(1200, 800); // Above breakpoint
      const safeInsets = EdgeInsets.zero;

      final geometry = DockGeometry.calculate(
        config: config,
        availableSize: size,
        safeInsets: safeInsets,
        textDirection: TextDirection.rtl, // RTL
      );

      expect(geometry.resolvedPlacement, DockPlacement.rightRail);
      expect(geometry.dockWidth, 50.0);
      expect(geometry.cornerReservations, const EdgeInsets.only(left: 50));
    });

    test('explicit leftRail stays left in RTL', () {
      const config = DockConfiguration(placement: DockPlacement.leftRail);
      const size = Size(800, 600);
      const safeInsets = EdgeInsets.zero;

      final geometry = DockGeometry.calculate(
        config: config,
        availableSize: size,
        safeInsets: safeInsets,
        textDirection: TextDirection.rtl,
      );

      // Explicit placement is not mirrored
      expect(geometry.resolvedPlacement, DockPlacement.leftRail);
    });
  });

  group('DockGeometry - Equality', () {
    test('equal geometries are equal', () {
      const geo1 = DockGeometry(
        resolvedPlacement: DockPlacement.leftRail,
        dockWidth: 50.0,
        dockHeight: 0.0,
        surfaceBounds: Rect.fromLTWH(50, 0, 750, 600),
        controlBounds: Rect.fromLTWH(0, 0, 800, 600),
        cornerReservations: EdgeInsets.only(right: 50),
        bodyOrigin: Offset(50, 100),
        titleBarHeight: 50.0,
        toolbarHeight: 50.0,
        dockBounds: Rect.fromLTWH(0, 0, 50, 600),
        dockUsableSections: [Rect.fromLTWH(0, 0, 50, 600)],
        titleUsableSections: [Rect.fromLTWH(50, 0, 750, 50)],
        toolbarUsableSections: [Rect.fromLTWH(50, 50, 750, 50)],
      );

      const geo2 = DockGeometry(
        resolvedPlacement: DockPlacement.leftRail,
        dockWidth: 50.0,
        dockHeight: 0.0,
        surfaceBounds: Rect.fromLTWH(50, 0, 750, 600),
        controlBounds: Rect.fromLTWH(0, 0, 800, 600),
        cornerReservations: EdgeInsets.only(right: 50),
        bodyOrigin: Offset(50, 100),
        titleBarHeight: 50.0,
        toolbarHeight: 50.0,
        dockBounds: Rect.fromLTWH(0, 0, 50, 600),
        dockUsableSections: [Rect.fromLTWH(0, 0, 50, 600)],
        titleUsableSections: [Rect.fromLTWH(50, 0, 750, 50)],
        toolbarUsableSections: [Rect.fromLTWH(50, 50, 750, 50)],
      );

      expect(geo1, geo2);
      expect(geo1.hashCode, geo2.hashCode);
    });

    test('different geometries are not equal', () {
      const geo1 = DockGeometry(
        resolvedPlacement: DockPlacement.leftRail,
        dockWidth: 50.0,
        dockHeight: 0.0,
        surfaceBounds: Rect.fromLTWH(50, 0, 750, 600),
        controlBounds: Rect.fromLTWH(0, 0, 800, 600),
        cornerReservations: EdgeInsets.only(right: 50),
        bodyOrigin: Offset(50, 100),
        titleBarHeight: 50.0,
        toolbarHeight: 50.0,
        dockBounds: Rect.fromLTWH(0, 0, 50, 600),
        dockUsableSections: [Rect.fromLTWH(0, 0, 50, 600)],
        titleUsableSections: [Rect.fromLTWH(50, 0, 750, 50)],
        toolbarUsableSections: [Rect.fromLTWH(50, 50, 750, 50)],
      );

      const geo2 = DockGeometry(
        resolvedPlacement: DockPlacement.rightRail,
        dockWidth: 50.0,
        dockHeight: 0.0,
        surfaceBounds: Rect.fromLTWH(0, 0, 750, 600),
        controlBounds: Rect.fromLTWH(0, 0, 800, 600),
        cornerReservations: EdgeInsets.only(left: 50),
        bodyOrigin: Offset(0, 100),
        titleBarHeight: 50.0,
        toolbarHeight: 50.0,
        dockBounds: Rect.fromLTWH(750, 0, 50, 600),
        dockUsableSections: [Rect.fromLTWH(750, 0, 50, 600)],
        titleUsableSections: [Rect.fromLTWH(0, 0, 750, 50)],
        toolbarUsableSections: [Rect.fromLTWH(0, 50, 750, 50)],
      );

      expect(geo1, isNot(geo2));
    });
  });

  group('DestinationState', () {
    test('creates with correct values', () {
      const state = DestinationState(
        destinationId: 'dest1',
        isInDock: true,
        isActive: true,
        dockIndex: 0,
      );

      expect(state.destinationId, 'dest1');
      expect(state.isInDock, true);
      expect(state.isActive, true);
      expect(state.dockIndex, 0);
    });

    test('copyWith preserves unchanged values', () {
      const original = DestinationState(
        destinationId: 'dest1',
        isInDock: true,
        isActive: false,
        dockIndex: 2,
      );

      final copy = original.copyWith(isActive: true);
      expect(copy.destinationId, original.destinationId);
      expect(copy.isInDock, original.isInDock);
      expect(copy.isActive, true);
      expect(copy.dockIndex, original.dockIndex);
    });

    test('equality and hashCode', () {
      const state1 = DestinationState(
        destinationId: 'dest1',
        isInDock: true,
        isActive: true,
        dockIndex: 0,
      );

      const state2 = DestinationState(
        destinationId: 'dest1',
        isInDock: true,
        isActive: true,
        dockIndex: 0,
      );

      const state3 = DestinationState(
        destinationId: 'dest2',
        isInDock: true,
        isActive: false,
        dockIndex: 1,
      );

      expect(state1, state2);
      expect(state1.hashCode, state2.hashCode);
      expect(state1, isNot(state3));
    });
  });

  group('DockController - Fixed Count Policy', () {
    test('shows first N destinations in dock', () {
      const config = DockConfiguration(
        itemPolicy: DockItemPolicy.fixedCount,
        fixedItemCount: 3,
      );

      final controller = DockController(
        configuration: config,
        authorizedDestinationIds: ['dest1', 'dest2', 'dest3', 'dest4', 'dest5'],
        activeDestinationId: 'dest1',
        onDestinationSelected: (_) async {},
      );

      final states = controller.getDestinationStates();
      expect(states.length, 5);

      // First 3 should be in dock
      expect(states[0].isInDock, true);
      expect(states[0].dockIndex, 0);
      expect(states[1].isInDock, true);
      expect(states[1].dockIndex, 1);
      expect(states[2].isInDock, true);
      expect(states[2].dockIndex, 2);

      // Last 2 should be drawer-only
      expect(states[3].isInDock, false);
      expect(states[3].dockIndex, -1);
      expect(states[4].isInDock, false);
      expect(states[4].dockIndex, -1);
    });

    test('marks active destination correctly', () {
      const config = DockConfiguration(
        itemPolicy: DockItemPolicy.fixedCount,
        fixedItemCount: 3,
      );

      final controller = DockController(
        configuration: config,
        authorizedDestinationIds: ['dest1', 'dest2', 'dest3'],
        activeDestinationId: 'dest2',
        onDestinationSelected: (_) async {},
      );

      final states = controller.getDestinationStates();
      expect(states[0].isActive, false);
      expect(states[1].isActive, true);
      expect(states[2].isActive, false);
    });

    test('getVisibleInDock returns only dock items', () {
      const config = DockConfiguration(
        itemPolicy: DockItemPolicy.fixedCount,
        fixedItemCount: 2,
      );

      final controller = DockController(
        configuration: config,
        authorizedDestinationIds: ['dest1', 'dest2', 'dest3'],
        activeDestinationId: 'dest1',
        onDestinationSelected: (_) async {},
      );

      final visible = controller.getVisibleInDock();
      expect(visible.length, 2);
      expect(visible[0].destinationId, 'dest1');
      expect(visible[1].destinationId, 'dest2');
    });

    test('getDrawerOnly returns overflow items', () {
      const config = DockConfiguration(
        itemPolicy: DockItemPolicy.fixedCount,
        fixedItemCount: 2,
      );

      final controller = DockController(
        configuration: config,
        authorizedDestinationIds: ['dest1', 'dest2', 'dest3', 'dest4'],
        activeDestinationId: 'dest1',
        onDestinationSelected: (_) async {},
      );

      final drawer = controller.getDrawerOnly();
      expect(drawer.length, 2);
      expect(drawer[0].destinationId, 'dest3');
      expect(drawer[1].destinationId, 'dest4');
    });
  });

  group('DockController - Unlimited Scrolling Policy', () {
    test('shows all destinations in dock', () {
      const config = DockConfiguration(
        itemPolicy: DockItemPolicy.unlimitedScrolling,
      );

      final controller = DockController(
        configuration: config,
        authorizedDestinationIds: ['dest1', 'dest2', 'dest3', 'dest4', 'dest5'],
        activeDestinationId: 'dest1',
        onDestinationSelected: (_) async {},
      );

      final states = controller.getDestinationStates();
      expect(states.length, 5);

      // All should be in dock
      for (var i = 0; i < states.length; i++) {
        expect(states[i].isInDock, true);
        expect(states[i].dockIndex, i);
      }
    });

    test('getDrawerOnly returns empty list', () {
      const config = DockConfiguration(
        itemPolicy: DockItemPolicy.unlimitedScrolling,
      );

      final controller = DockController(
        configuration: config,
        authorizedDestinationIds: ['dest1', 'dest2', 'dest3'],
        activeDestinationId: 'dest1',
        onDestinationSelected: (_) async {},
      );

      final drawer = controller.getDrawerOnly();
      expect(drawer, isEmpty);
    });
  });

  group('DockController - Destination Queries', () {
    test('getDestinationState returns correct state', () {
      const config = DockConfiguration();
      final controller = DockController(
        configuration: config,
        authorizedDestinationIds: ['dest1', 'dest2', 'dest3'],
        activeDestinationId: 'dest2',
        onDestinationSelected: (_) async {},
      );

      final state = controller.getDestinationState('dest2');
      expect(state, isNotNull);
      expect(state!.destinationId, 'dest2');
      expect(state.isActive, true);
    });

    test('getDestinationState returns null for unknown ID', () {
      const config = DockConfiguration();
      final controller = DockController(
        configuration: config,
        authorizedDestinationIds: ['dest1', 'dest2'],
        activeDestinationId: 'dest1',
        onDestinationSelected: (_) async {},
      );

      final state = controller.getDestinationState('unknown');
      expect(state, isNull);
    });

    test('getActiveDockIndex returns correct index', () {
      const config = DockConfiguration();
      final controller = DockController(
        configuration: config,
        authorizedDestinationIds: ['dest1', 'dest2', 'dest3'],
        activeDestinationId: 'dest2',
        onDestinationSelected: (_) async {},
      );

      expect(controller.getActiveDockIndex(), 1);
    });

    test('getActiveDockIndex returns -1 for drawer-only active', () {
      const config = DockConfiguration(
        itemPolicy: DockItemPolicy.fixedCount,
        fixedItemCount: 2,
      );

      final controller = DockController(
        configuration: config,
        authorizedDestinationIds: ['dest1', 'dest2', 'dest3'],
        activeDestinationId: 'dest3', // Drawer-only
        onDestinationSelected: (_) async {},
      );

      expect(controller.getActiveDockIndex(), -1);
    });
  });

  group('DockController - Selection', () {
    test('selectDestination calls callback', () async {
      const config = DockConfiguration();
      String? selectedId;

      final controller = DockController(
        configuration: config,
        authorizedDestinationIds: ['dest1', 'dest2', 'dest3'],
        activeDestinationId: 'dest1',
        onDestinationSelected: (id) async {
          selectedId = id;
        },
      );

      await controller.selectDestination('dest2');
      expect(selectedId, 'dest2');
    });

    test('selectDestination throws for unauthorized destination', () {
      const config = DockConfiguration();

      final controller = DockController(
        configuration: config,
        authorizedDestinationIds: ['dest1', 'dest2'],
        activeDestinationId: 'dest1',
        onDestinationSelected: (_) async {},
      );

      expect(
        () => controller.selectDestination('unauthorized'),
        throwsArgumentError,
      );
    });
  });
}
