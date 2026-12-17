import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:jcore/jux.dart' show IBar;

import 'dock_placement.dart';
import 'workspace_size_class.dart';

typedef WorkspaceLayoutDefaultsLoader =
    Future<WorkspaceLayoutDefaults> Function();

typedef _Json = Map<String, Object?>;

_Json _object(Object? value) => value is _Json ? value : const {};
double? _number(Object? value, double min, double max) =>
    value is num && value.isFinite && value >= min && value <= max
    ? value.toDouble()
    : null;
bool? _flag(Object? value) => value is bool ? value : null;

double? _dimension(String key, Object? value) {
  final (min, max) = WorkspaceLayoutDefaults.ranges[key]!;
  return _number(value, min, max);
}

T? _choice<T extends Enum>(List<T> values, Object? name) =>
    values.where((value) => value.name == name).firstOrNull;

/// A physical corner with inward distances, or fractions of available travel.
@immutable
class WorkspaceButtonPosition {
  const WorkspaceButtonPosition.corner(Alignment this.anchor, this.inset)
    : relative = null;
  const WorkspaceButtonPosition.relative(Offset this.relative)
    : anchor = null,
      inset = Offset.zero;

  final Alignment? anchor;
  final Offset inset;
  final Offset? relative;

  static WorkspaceButtonPosition? _parse(Object? value) {
    final position = _object(value);
    if (position['relative'] case [final x, final y]
        when position.length == 1) {
      final dx = _dimension('relative', x);
      final dy = _dimension('relative', y);
      if (dx != null && dy != null) {
        return WorkspaceButtonPosition.relative(Offset(dx, dy));
      }
    }
    if (position.length != 3) return null;
    final anchor = switch (position['anchor']) {
      'topLeft' => Alignment.topLeft,
      'topRight' => Alignment.topRight,
      'bottomLeft' => Alignment.bottomLeft,
      'bottomRight' => Alignment.bottomRight,
      _ => null,
    };
    final x = _dimension('xDp', position['xDp']);
    final y = _dimension('yDp', position['yDp']);
    if (anchor == null || x == null || y == null) return null;
    return WorkspaceButtonPosition.corner(anchor, Offset(x, y));
  }

  Rect target(Rect bounds, double extent) {
    final travel = Offset(bounds.width - extent, bounds.height - extent);
    final fraction = relative;
    final origin = fraction != null
        ? Offset(travel.dx * fraction.dx, travel.dy * fraction.dy)
        : Offset(
            anchor!.x < 0 ? inset.dx : travel.dx - inset.dx,
            anchor!.y < 0 ? inset.dy : travel.dy - inset.dy,
          );
    return (bounds.topLeft + origin) & Size.square(extent);
  }
}

@immutable
class WorkspaceButtonSettings {
  const WorkspaceButtonSettings({
    required this.sizeDp,
    required this.position,
    this.visible = true,
  });

  final double sizeDp;
  final WorkspaceButtonPosition position;
  final bool visible;

  WorkspaceButtonSettings _merge(Object? value) {
    final button = _object(value);
    if (button.isEmpty) return this;
    return WorkspaceButtonSettings(
      sizeDp: _dimension('sizeDp', button['sizeDp']) ?? sizeDp,
      position: WorkspaceButtonPosition._parse(button['position']) ?? position,
      visible: _flag(button['visible']) ?? visible,
    );
  }
}

/// The host base and optional catalog. Resolve from this same base on each
/// display change. The returned settings describe requests before live fitting.
@immutable
class WorkspaceLayoutDefaults {
  /// Inclusive numeric limits shared by the editor, resolver and local store.
  static const ranges = <String, (double, double)>{
    'sizeDp': (28, 160),
    'thicknessDp': (32, 72),
    'itemOffsetDp': (-10000, 10000),
    'titleBarHeightDp': (36, 80),
    'toolbarHeightDp': (36, 80),
    'titleFontSizeSp': (12, 36),
    'relative': (0, 1),
    'xDp': (0, 10000),
    'yDp': (0, 10000),
  };

  const WorkspaceLayoutDefaults({
    this.breakpointCompactToMedium = kNativeWorkspaceBreakpoint,
    this.minWidthForSideDock,
    this.span,
    this.minCol = IBar.panelMinimum,
    this.itemPolicy,
    this.fixedItemCount = 3,
    this.placement = DockPlacement.auto,
    this.dockVisible = true,
    this.itemOffsetDp = 0,
    this.useSafeArea = true,
    this.autoHideOnKeyboard = false,
    this.primaryMenu = const WorkspaceButtonSettings(
      sizeDp: 44,
      position: WorkspaceButtonPosition.corner(Alignment.topLeft, Offset(3, 3)),
    ),
    this.secondaryMenu = const WorkspaceButtonSettings(
      sizeDp: 44,
      position: WorkspaceButtonPosition.corner(
        Alignment.topRight,
        Offset(3, 3),
      ),
    ),
    this.fab = const WorkspaceButtonSettings(
      sizeDp: 56,
      position: WorkspaceButtonPosition.corner(
        Alignment.bottomRight,
        Offset(16, 16),
      ),
    ),
    this.barHeights = const BarHeights(),
    this.catalog,
  });

  final double breakpointCompactToMedium;
  final double? minWidthForSideDock;
  final double? span;
  final int minCol;

  /// A host without any server configuration retains its primary destinations.
  final DockItemPolicy? itemPolicy;
  final int fixedItemCount;
  final DockPlacement placement;
  final bool dockVisible;
  final double itemOffsetDp;
  final bool useSafeArea;
  final bool autoHideOnKeyboard;
  final WorkspaceButtonSettings primaryMenu;
  final WorkspaceButtonSettings secondaryMenu;
  final WorkspaceButtonSettings fab;
  final BarHeights barHeights;
  final WorkspaceLayoutCatalog? catalog;

  DockPlacement get visiblePlacement =>
      dockVisible ? placement : DockPlacement.hiddenDrawer;

  factory WorkspaceLayoutDefaults.fromJson(Map<String, Object?> json) {
    if (json['schemaVersion'] != 1) {
      throw const FormatException('Unsupported workspace layout schema');
    }
    final rules = _object(json['rules']);
    final dock = _object(rules['dock']);
    final workspace = _object(rules['workspaceBar']);
    final columns = _object(rules['panelBar'])['minCol'];
    final count = dock['fixedItemCount'];
    return WorkspaceLayoutDefaults(
      breakpointCompactToMedium:
          _number(dock['breakpointCompactToMedium'], 1, 10000) ??
          kNativeWorkspaceBreakpoint,
      minWidthForSideDock: _number(workspace['minWidthForSideDock'], 0, 10000),
      span: _number(workspace['span'], IBar.defaultSpan.toDouble(), 10000),
      minCol: columns is int && columns >= IBar.panelMinimum && columns <= 100
          ? columns
          : IBar.panelMinimum,
      itemPolicy:
          _choice(DockItemPolicy.values, dock['itemPolicy']) ??
          DockItemPolicy.fixedCount,
      fixedItemCount: count is int && count > 0 ? count : 3,
    )._merge(
      _object(json['defaults']),
      catalog: WorkspaceLayoutCatalog._parse(json['catalog']),
    );
  }

  /// [user] is a separate, already scoped version 1 preferences document.
  /// A host response cannot supply personal choices through the catalog.
  WorkspaceLayoutDefaults resolve({
    required TargetPlatform platform,
    required Size size,
    required double pixelRatio,
    EdgeInsets safeInsets = EdgeInsets.zero,
    List<DisplayFeature> displayFeatures = const [],
    Map<String, Object?>? user,
  }) {
    final presets = catalog;
    var layout = this;
    if (presets != null) {
      final name = platform.name.toLowerCase();
      final platformLayer = _object(
        presets._platforms[name] ?? presets._platforms[platform.name],
      );
      layout = _merge(_object(platformLayer['defaults']));
      final device = presets._match(
        name,
        size,
        pixelRatio,
        safeInsets,
        displayFeatures,
      );
      if (device != null) layout = layout._merge(device, allowUnsafeArea: true);
    }
    if (user != null && user['schemaVersion'] == 1) {
      layout = layout.withOverrides(_object(user['overrides']));
    }
    return layout;
  }

  /// Filters personal edits without filling omitted values from defaults.
  /// Only these fields may cross the local storage boundary.
  static Map<String, Map<String, Object?>> validateOverrides(Object? input) {
    final values = _object(input);
    final dock = _object(values['dock']);
    final controls = _object(values['controls']);
    final bars = _object(values['panelBars']);
    final result = <String, Map<String, Object?>>{
      'dock': {
        'placement': ?_choice(DockPlacement.values, dock['placement'])?.name,
        for (final key in ['thicknessDp', 'itemOffsetDp'])
          key: ?_dimension(key, dock[key]),
        'visible': ?_flag(dock['visible']),
      },
      'controls': {
        for (final key in ['useSafeArea', 'autoHideOnKeyboard'])
          key: ?_flag(controls[key]),
      },
      'panelBars': {
        for (final key in [
          'titleBarHeightDp',
          'toolbarHeightDp',
          'titleFontSizeSp',
        ])
          key: ?_dimension(key, bars[key]),
        if (bars.containsKey('titleFontSizeSp') &&
            bars['titleFontSizeSp'] == null)
          'titleFontSizeSp': null,
      },
    };
    for (final name in ['primaryMenu', 'secondaryMenu', 'fab']) {
      final button = _object(values[name]);
      final raw = _object(button['position']);
      final position = WorkspaceButtonPosition._parse(raw);
      result[name] = {
        'sizeDp': ?_dimension('sizeDp', button['sizeDp']),
        'visible': ?_flag(button['visible']),
        if (position != null)
          'position': Map<String, Object?>.unmodifiable(
            position.relative == null
                ? raw
                : {
                    'relative': List<double>.unmodifiable([
                      position.relative!.dx,
                      position.relative!.dy,
                    ]),
                  },
          ),
      };
    }
    result.removeWhere((_, fields) => fields.isEmpty);
    return result;
  }

  /// Applies sparse personal choices without changing the developer rules.
  WorkspaceLayoutDefaults withOverrides(Map<String, Object?> overrides) =>
      _merge(overrides, allowUnsafeArea: true);

  WorkspaceLayoutDefaults _merge(
    _Json values, {
    bool allowUnsafeArea = false,
    WorkspaceLayoutCatalog? catalog,
  }) {
    final dock = _object(values['dock']);
    final bars = _object(values['panelBars']);
    final controls = _object(values['controls']);
    final safe = _flag(controls['useSafeArea']);
    return WorkspaceLayoutDefaults(
      catalog: catalog,
      breakpointCompactToMedium: breakpointCompactToMedium,
      minWidthForSideDock: minWidthForSideDock,
      span: span,
      minCol: minCol,
      itemPolicy: itemPolicy,
      fixedItemCount: fixedItemCount,
      placement: _choice(DockPlacement.values, dock['placement']) ?? placement,
      dockVisible: _flag(dock['visible']) ?? dockVisible,
      itemOffsetDp:
          _dimension('itemOffsetDp', dock['itemOffsetDp']) ?? itemOffsetDp,
      useSafeArea: allowUnsafeArea || safe == true
          ? safe ?? useSafeArea
          : useSafeArea,
      autoHideOnKeyboard:
          _flag(controls['autoHideOnKeyboard']) ?? autoHideOnKeyboard,
      primaryMenu: primaryMenu._merge(values['primaryMenu']),
      secondaryMenu: secondaryMenu._merge(values['secondaryMenu']),
      fab: fab._merge(values['fab']),
      barHeights: BarHeights(
        dockThickness:
            _dimension('thicknessDp', dock['thicknessDp']) ??
            barHeights.dockThickness,
        titleBarHeight:
            _dimension('titleBarHeightDp', bars['titleBarHeightDp']) ??
            barHeights.titleBarHeight,
        toolbarHeight:
            _dimension('toolbarHeightDp', bars['toolbarHeightDp']) ??
            barHeights.toolbarHeight,
        titleFontSize:
            bars.containsKey('titleFontSizeSp') &&
                bars['titleFontSizeSp'] == null
            ? null
            : _dimension('titleFontSizeSp', bars['titleFontSizeSp']) ??
                  barHeights.titleFontSize,
      ),
    );
  }
}

/// Versioned, optional presentation layers. Only a single verified match
/// may change the platform layout. No hardware identity is inferred.
@immutable
class WorkspaceLayoutCatalog {
  const WorkspaceLayoutCatalog._(this._platforms, this._devices);
  final _Json _platforms;
  final List<_Json> _devices;

  // A caller can reuse or edit the decoded response after loading. Match
  // only the revision and conditions that passed validation together.
  static Object? _snapshot(Object? value) => switch (value) {
    final _Json map => {for (final e in map.entries) e.key: _snapshot(e.value)},
    final List<Object?> list => list.map(_snapshot).toList(growable: false),
    _ => value,
  };

  static WorkspaceLayoutCatalog? _parse(Object? value) {
    final json = _object(value);
    final revision = json['catalogRevision'];
    if (json['schemaVersion'] != 1 || revision is! int || revision < 1) {
      return null;
    }
    final devices = json['devices'];
    return WorkspaceLayoutCatalog._(_object(_snapshot(json['platforms'])), [
      if (devices is List<Object?>)
        for (final device in devices.whereType<_Json>())
          if (_verified(device)) _object(_snapshot(device)),
    ]);
  }

  static bool _verified(_Json device) {
    final id = device['id'];
    final revision = device['revision'];
    final evidence = device['evidence'];
    if (device['status'] != 'verified' ||
        id is! String ||
        id.trim().isEmpty ||
        revision is! int ||
        revision < 1 ||
        evidence is! String ||
        evidence.trim().isEmpty ||
        device['defaults'] is! _Json) {
      return false;
    }
    final link = Uri.tryParse(evidence);
    if (link == null ||
        link.pathSegments.isEmpty ||
        link.pathSegments.last.isEmpty) {
      return false;
    }
    return link.scheme == 'https' && link.host.isNotEmpty ||
        !link.hasScheme &&
            !link.hasAuthority &&
            link.path.isNotEmpty &&
            (link.path.contains('/') || link.path.endsWith('.md'));
  }

  _Json? _match(
    String platform,
    Size size,
    double ratio,
    EdgeInsets insets,
    List<DisplayFeature> features,
  ) {
    if (_devices.isEmpty ||
        !size.isFinite ||
        size.isEmpty ||
        !ratio.isFinite ||
        ratio <= 0) {
      return null;
    }
    final postures = {
      for (final feature in features)
        if (feature.type == DisplayFeatureType.fold ||
            feature.type == DisplayFeatureType.hinge)
          switch (feature.state) {
            DisplayFeatureState.postureFlat => 'flat',
            DisplayFeatureState.postureHalfOpened => 'halfOpened',
            _ => null,
          },
    };
    final signals = {
      'windowWidthDp': size.width,
      'windowHeightDp': size.height,
      'orientation': size.width > size.height ? 'landscape' : 'portrait',
      'pixelRatio': ratio,
      'foldState': postures.length == 1 ? postures.single : null,
    };
    final edges = {
      'left': insets.left,
      'top': insets.top,
      'right': insets.right,
      'bottom': insets.bottom,
    };
    bool matches(_Json match) {
      final name = match['platform'];
      if (name is! String ||
          name.toLowerCase() != platform ||
          match.length < 2) {
        return false;
      }
      for (final entry in match.entries) {
        final value = entry.value;
        if (entry.key == 'platform') continue;
        if (entry.key == 'safeInsetsDp') {
          final requested = _object(value);
          if (requested.isEmpty ||
              requested.entries.any(
                (edge) => edge.value is! num || edges[edge.key] != edge.value,
              )) {
            return false;
          }
        } else if (value == null || signals[entry.key] != value) {
          return false;
        }
      }
      return true;
    }

    _Json? selected;
    for (final device in _devices) {
      if (!matches(_object(device['match']))) continue;
      if (selected != null) return null;
      selected = _object(device['defaults']);
    }
    return selected;
  }
}
