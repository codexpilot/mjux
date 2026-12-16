/// Tests for backward compatibility and migration of dock placement preferences.
///
/// Top dock placement was removed per design decision 2026-12-16.
/// This test verifies that previously saved "topBar" preferences
/// gracefully fall back to Auto placement.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:mjux/src/workspace/dock_placement.dart';

void main() {
  group('DockPlacement backward compatibility', () {
    test('topBar preference string does not match any enum value', () {
      // Simulate loading a saved "topBar" preference
      const savedPlacement = 'topBar';

      // The adaptive_workspace_renderer.dart code does:
      // DockPlacement.values.firstWhere((p) => p.name == savedPlacement, orElse: () => auto)
      final resolved = DockPlacement.values.firstWhere(
        (p) => p.name == savedPlacement,
        orElse: () => DockPlacement.auto,
      );

      // Should fall back to auto
      expect(resolved, DockPlacement.auto);
    });

    test('all current placement names parse correctly', () {
      // Verify all current placements can be parsed from their name
      for (final placement in DockPlacement.values) {
        final parsed = DockPlacement.values.firstWhere(
          (p) => p.name == placement.name,
          orElse: () => DockPlacement.auto,
        );
        expect(parsed, placement);
      }
    });

    test('invalid placement names fall back to auto', () {
      const invalidNames = ['top', 'topbar', 'TOP_BAR', 'invalid', ''];

      for (final name in invalidNames) {
        final resolved = DockPlacement.values.firstWhere(
          (p) => p.name == name,
          orElse: () => DockPlacement.auto,
        );
        expect(
          resolved,
          DockPlacement.auto,
          reason: 'Invalid placement "$name" should fall back to auto',
        );
      }
    });

    test('permitted placements are auto, leftRail, rightRail, bottomBar, hiddenDrawer', () {
      final names = DockPlacement.values.map((p) => p.name).toSet();

      expect(names, {'auto', 'leftRail', 'rightRail', 'bottomBar', 'hiddenDrawer'});
      expect(names.contains('topBar'), isFalse);
    });

    test('isHorizontal only returns true for bottomBar', () {
      expect(DockPlacement.auto.isHorizontal, isFalse);
      expect(DockPlacement.leftRail.isHorizontal, isFalse);
      expect(DockPlacement.rightRail.isHorizontal, isFalse);
      expect(DockPlacement.bottomBar.isHorizontal, isTrue);
      expect(DockPlacement.hiddenDrawer.isHorizontal, isFalse);
    });

    test('isSide returns true for leftRail and rightRail', () {
      expect(DockPlacement.auto.isSide, isFalse);
      expect(DockPlacement.leftRail.isSide, isTrue);
      expect(DockPlacement.rightRail.isSide, isTrue);
      expect(DockPlacement.bottomBar.isSide, isFalse);
      expect(DockPlacement.hiddenDrawer.isSide, isFalse);
    });
  });
}
