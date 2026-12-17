import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mjux/mjux.dart';

const match = {
  'platform': 'android',
  'orientation': 'landscape',
  'windowWidthDp': 1024,
  'windowHeightDp': 768,
  'pixelRatio': 2.625,
  'safeInsetsDp': {'left': 12, 'right': 0},
  'foldState': 'flat',
};
const verified = {
  'id': 'trial',
  'revision': 2,
  'status': 'verified',
  'evidence': 'evidence/trial-2.md',
  'match': match,
  'defaults': {
    'dock': {'placement': 'bottomBar'},
    'controls': {'useSafeArea': false},
    'panelBars': {'titleFontSizeSp': 22},
  },
};
const flat = ui.DisplayFeature(
  bounds: Rect.fromLTWH(512, 0, 0, 768),
  type: ui.DisplayFeatureType.fold,
  state: ui.DisplayFeatureState.postureFlat,
);

WorkspaceLayoutDefaults source(List<Object?> devices, {int version = 1}) =>
    WorkspaceLayoutDefaults.fromJson({
      'schemaVersion': 1,
      'rules': {
        'workspaceBar': {'span': 180},
        'panelBar': {'minCol': 3},
      },
      'defaults': {
        'controls': {'useSafeArea': false},
        'primaryMenu': {'sizeDp': 44},
        'dock': {'thicknessDp': 56},
      },
      'catalog': {
        'schemaVersion': version,
        'catalogRevision': 1,
        'platforms': {
          'android': {
            'defaults': {
              'primaryMenu': {'sizeDp': 48},
              'controls': {'useSafeArea': false},
              'rules': {
                'panelBar': {'minCol': 9},
              },
            },
          },
        },
        'devices': devices,
      },
    });

WorkspaceLayoutDefaults resolve(
  WorkspaceLayoutDefaults settings, {
  List<ui.DisplayFeature> features = const [flat],
  Size size = const Size(1024, 768),
  double ratio = 2.625,
  EdgeInsets insets = const EdgeInsets.only(left: 12),
  Map<String, Object?>? user,
}) => settings.resolve(
  platform: TargetPlatform.android,
  size: size,
  pixelRatio: ratio,
  safeInsets: insets,
  displayFeatures: features,
  user: user,
);

void main() {
  test('verified display defaults yield to explicit edits and reset', () {
    final settings = source([verified]);
    final preset = resolve(settings);
    expect(preset.useSafeArea, isFalse);
    expect(preset.placement, DockPlacement.bottomBar);
    expect(preset.primaryMenu.sizeDp, 48);
    expect(preset.barHeights.titleFontSize, 22);
    final edited = resolve(
      settings,
      user: {
        'schemaVersion': 1,
        'overrides': {
          'controls': {'useSafeArea': true},
          'dock': {'placement': 'rightRail', 'itemOffsetDp': -14},
          'panelBars': {'titleFontSizeSp': null},
          'primaryMenu': {
            'position': {
              'relative': [0.3, 0.8],
            },
          },
          'rules': {
            'workspaceBar': {'span': 220},
          },
        },
      },
    );
    expect(edited.placement, DockPlacement.rightRail);
    expect(edited.itemOffsetDp, -14);
    expect(edited.useSafeArea, isTrue);
    expect(edited.primaryMenu.position.relative, const Offset(.3, .8));
    expect(edited.primaryMenu.position.anchor, isNull);
    expect(edited.barHeights.titleFontSize, isNull);
    expect(edited.span, 180);
    expect(edited.minCol, 3);
    expect(resolve(settings).useSafeArea, isFalse);
  });

  test('skip unverified, ambiguous, unknown and malformed conditions', () {
    for (final devices in [
      [
        verified,
        {...verified, 'id': 'another'},
      ],
      [
        {...verified, 'status': 'candidate'},
      ],
      [
        {...verified, 'status': 'withdrawn'},
      ],
      [
        {...verified, 'evidence': ''},
      ],
      [
        {...verified, 'evidence': 'javascript:invalid'},
      ],
      [
        {...verified, 'revision': 0},
      ],
      for (final condition in <Map<String, Object?>>[
        {},
        {...match, 'model': 'example'},
        {...match, 'windowHeightDp': '768'},
        {
          ...match,
          'safeInsetsDp': {'unknown': 12},
        },
        {
          ...match,
          'safeInsetsDp': {'left': -1},
        },
        {...match, 'orientation': 'portrait'},
      ])
        [
          {...verified, 'match': condition},
        ],
    ]) {
      final result = resolve(source(devices));
      expect(result.placement, DockPlacement.auto, reason: devices.toString());
      expect(result.useSafeArea, isTrue);
      expect(result.primaryMenu.sizeDp, 48);
    }
  });

  test('a catalog retains the validated revision after loading', () {
    final condition = Map<String, Object?>.of(match);
    final settings = source([
      {...verified, 'match': condition},
    ]);
    condition.remove('foldState');
    expect(resolve(settings, features: []).useSafeArea, isTrue);
    expect(resolve(settings).useSafeArea, isFalse);
  });

  test('display signals must match independently each time', () {
    final settings = source([verified]);
    const half = ui.DisplayFeature(
      bounds: Rect.fromLTWH(512, 0, 0, 768),
      type: ui.DisplayFeatureType.fold,
      state: ui.DisplayFeatureState.postureHalfOpened,
    );
    for (final fallback in [
      resolve(settings, features: []),
      resolve(settings, features: [half]),
      resolve(settings, features: [flat, half]),
      resolve(settings, size: const Size(768, 1024)),
      resolve(settings, ratio: 2),
      resolve(settings, insets: const EdgeInsets.only(right: 12)),
    ]) {
      expect(fallback.placement, DockPlacement.auto);
      expect(fallback.useSafeArea, isTrue);
    }
    expect(resolve(settings).placement, DockPlacement.bottomBar);
  });

  test('invalid catalog and bad values preserve usable base fields', () {
    final settings = resolve(source([verified], version: 2));
    expect(settings.primaryMenu.sizeDp, 44);
    expect(settings.barHeights.dockThickness, 56);
    expect(settings.useSafeArea, isTrue);
    final bad = WorkspaceLayoutDefaults.fromJson({
      'schemaVersion': 1,
      'rules': {
        'workspaceBar': {'span': 120},
        'panelBar': {'minCol': 1},
        'dock': {'itemPolicy': 'other', 'fixedItemCount': -1},
      },
      'defaults': {
        'primaryMenu': {
          'sizeDp': double.nan,
          'position': {'anchor': 'topRight', 'xDp': 5},
        },
        'dock': {'visible': false, 'placement': 'rightRail'},
      },
    });
    expect(bad.span, isNull);
    expect(bad.minCol, 2);
    expect(bad.itemPolicy, DockItemPolicy.fixedCount);
    expect(bad.fixedItemCount, 3);
    expect(bad.dockVisible, isFalse);
    expect(bad.placement, DockPlacement.rightRail);
    expect(bad.primaryMenu.sizeDp, 44);
    expect(bad.primaryMenu.position.anchor, Alignment.topLeft);
    for (final position in [
      {
        'relative': [1.1, .4],
      },
      {
        'relative': [0, 0],
        'anchor': 'bottomRight',
      },
      {'anchor': 'topRight', 'xDp': -1, 'yDp': 2},
    ]) {
      final edited = resolve(
        bad,
        user: {
          'schemaVersion': 1,
          'overrides': {
            'primaryMenu': {'position': position, 'visible': false},
          },
        },
      );
      expect(edited.primaryMenu.position.anchor, Alignment.topLeft);
      expect(edited.primaryMenu.visible, isFalse);
    }
  });
}
