import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'workspace_layout_defaults.dart';

typedef WorkspacePreferenceScope = ({
  String appKey,
  String userKey,
  String workspaceKey,
});

extension WorkspacePreferenceKeys on WorkspacePreferenceScope {
  Map<String, String> get metadata => {
    'appKey': appKey,
    'userKey': userKey,
    'workspaceKey': workspaceKey,
  };

  String get storageKey =>
      'mjux.workspace.v1.${base64Url.encode(utf8.encode(jsonEncode(metadata)))}';
}

typedef WorkspaceOverrides = Map<String, Map<String, Object?>>;

enum WorkspacePreferenceReset {
  positions,
  navigation,
  dimensions,
  dock,
  controls,
  primaryMenu,
  secondaryMenu,
  fab,
  panelBars,
  all,
}

/// Apply edits to a sparse request. Positions replace both coordinates together.
WorkspaceOverrides editWorkspaceOverrides(
  WorkspaceOverrides current,
  Map<String, Object?> changes, {
  Set<WorkspacePreferenceReset> resets = const {},
}) {
  final result = <String, Map<String, Object?>>{
    for (final group in current.entries) group.key: {...group.value},
  };
  for (final section in resets) {
    switch (section) {
      case WorkspacePreferenceReset.all:
        result.clear();
      case WorkspacePreferenceReset.positions:
        for (final key in ['primaryMenu', 'secondaryMenu', 'fab']) {
          result[key]?.remove('position');
        }
      case WorkspacePreferenceReset.navigation:
        result['dock']?.remove('placement');
        result['dock']?.remove('visible');
        result['controls']?.remove('useSafeArea');
      case WorkspacePreferenceReset.dimensions:
        result['dock']?.remove('thicknessDp');
        result.remove('panelBars');
      default:
        result.remove(section.name);
    }
  }
  for (final group in WorkspaceLayoutDefaults.validateOverrides(
    changes,
  ).entries) {
    (result[group.key] ??= {}).addAll(group.value);
  }
  return Map.unmodifiable({
    for (final group in result.entries)
      if (group.value.isNotEmpty)
        group.key: Map<String, Object?>.unmodifiable(group.value),
  });
}

/// A single workspace's explicit edits. No owner means session-only storage.
/// The owner disposes this controller when its session ends.
class WorkspaceLayoutPreferences extends ChangeNotifier {
  WorkspaceLayoutPreferences({
    WorkspacePreferenceScope? scope,
    Map<String, Object?>? initial,
    Future<SharedPreferences> Function() open = SharedPreferences.getInstance,
  }) : _open = open,
       isLegacy = false,
       scope =
           scope == null ||
               scope.metadata.values.any((key) => key.trim().isEmpty)
           ? null
           : scope {
    _overrides = _decode(initial, requireScope: false) ?? const {};
    ready = _load();
  }

  /// Compatibility for hosts that have not opted into the scoped rollout.
  WorkspaceLayoutPreferences.legacy()
    : scope = null,
      isLegacy = true,
      _open = SharedPreferences.getInstance {
    _overrides = const {};
    ready = _load();
  }

  final bool isLegacy;
  final WorkspacePreferenceScope? scope;
  final Future<SharedPreferences> Function() _open;
  late final Future<void> ready;
  late WorkspaceOverrides _overrides;
  WorkspaceOverrides get overrides => _overrides;
  String? _error;
  String? get error => _error;
  bool _disposed = false;
  bool _loaded = false;
  bool _readFailed = false;
  final _pending = <WorkspaceOverrides Function(WorkspaceOverrides)>[];

  // Serialize disk operations, including migration and rapid remounts, across
  // controllers. A failed write must not block subsequent confirmed edits.
  static final _writes = <WorkspacePreferenceScope?, Future<void>>{};
  static const _legacyOwner = 'mjux.workspace.legacyOwner';
  Future<void> _ordered(Future<void> Function() action) async {
    final key = scope;
    final previous = _writes[key];
    final run = (previous ?? Future<void>.value()).then((_) => action());
    final tail = run.catchError((Object _) {});
    _writes[key] = tail;
    try {
      await run;
    } finally {
      if (identical(_writes[key], tail)) _writes.remove(key);
    }
  }

  WorkspaceOverrides? _decode(Object? document, {required bool requireScope}) {
    if (document is! Map<String, Object?> || document['schemaVersion'] != 1)
      return null;
    if (requireScope || document.containsKey('scope')) {
      final owner = document['scope'];
      if (scope == null ||
          owner is! Map<String, Object?> ||
          !mapEquals<String, Object?>(owner, scope!.metadata))
        return null;
    }
    final fields = document['overrides'];
    if (fields is! Map<String, Object?>) return null;
    return editWorkspaceOverrides(const {}, fields);
  }

  WorkspaceOverrides _legacy(SharedPreferences prefs) {
    final placement = prefs.get('workspace_dock_placement');
    return WorkspaceLayoutDefaults.validateOverrides({
      'dock': {
        'placement': placement == 'topBar' ? 'auto' : placement,
        'thicknessDp': prefs.get('workspace_dock_thickness'),
      },
      'controls': {'useSafeArea': prefs.get('workspace_use_safe_area')},
      'panelBars': {
        'titleBarHeightDp': prefs.get('workspace_title_height'),
        'toolbarHeightDp': prefs.get('workspace_toolbar_height'),
        'titleFontSizeSp': ?prefs.get('workspace_title_font_size'),
      },
    });
  }

  Future<void> _load() async {
    final owner = scope;
    if (owner == null && !isLegacy) {
      _loaded = true;
      return;
    }
    final initial = _overrides;
    try {
      await _ordered(() async {
        final prefs = await _open();
        if (_disposed && _pending.isEmpty) return;
        final stored = owner == null ? null : prefs.get(owner.storageKey);
        var loaded = initial;
        if (owner == null) {
          loaded = editWorkspaceOverrides(initial, _legacy(prefs));
        } else if (stored != null) {
          // A damaged or newer record must never resurrect legacy choices.
          try {
            if (stored is String) {
              loaded =
                  _decode(jsonDecode(stored), requireScope: true) ?? loaded;
            }
          } on FormatException {
            // Keep the initial fallback until the next explicit save.
          }
        } else {
          final claimed = prefs.get(_legacyOwner);
          if (claimed == null || claimed == owner.storageKey) {
            final legacy = _legacy(prefs);
            if (legacy.isNotEmpty) {
              loaded = editWorkspaceOverrides(loaded, legacy);
              try {
                if (claimed == null &&
                    !await prefs.setString(_legacyOwner, owner.storageKey)) {
                  throw StateError('Legacy owner was not saved');
                }
                await _write(prefs, loaded);
              } catch (_) {
                _error = _saveError;
              }
            }
          }
        }
        for (final edit in _pending) {
          loaded = edit(loaded);
        }
        _overrides = loaded;
      });
    } catch (_) {
      // Never replace a record we could not read with partial edits.
      _readFailed = true;
      _error = 'Workspace settings could not be loaded. Changes will stay in this session.';
    } finally {
      _loaded = true;
      _pending.clear();
      if (!_disposed) notifyListeners();
    }
  }

  static const _saveError =
      'Workspace settings could not be saved. Changes are available in this session.';
  Future<void> _write(
    SharedPreferences prefs,
    WorkspaceOverrides values,
  ) async {
    if (isLegacy) {
      await _writeLegacy(prefs, values);
      return;
    }
    final json = jsonEncode({
      'schemaVersion': 1,
      'scope': scope!.metadata,
      'legacyMigrated': true,
      'overrides': values,
    });
    if (!await prefs.setString(scope!.storageKey, json)) {
      throw StateError('Workspace preferences write failed');
    }
  }

  Future<void> _writeLegacy(
    SharedPreferences prefs,
    WorkspaceOverrides values,
  ) async {
    final dock = values['dock'];
    final bars = values['panelBars'];
    final entries = <String, Object?>{
      'workspace_dock_placement': dock?['visible'] == false
          ? 'hiddenDrawer'
          : dock?['placement'],
      'workspace_use_safe_area': values['controls']?['useSafeArea'],
      'workspace_dock_thickness': dock?['thicknessDp'],
      'workspace_title_height': bars?['titleBarHeightDp'],
      'workspace_toolbar_height': bars?['toolbarHeightDp'],
      'workspace_title_font_size': bars?['titleFontSizeSp'],
    };
    for (final entry in entries.entries) {
      if (prefs.get(entry.key) == entry.value) continue;
      final success = await switch (entry.value) {
        final String s => prefs.setString(entry.key, s),
        final bool b => prefs.setBool(entry.key, b),
        final double d => prefs.setDouble(entry.key, d),
        _ => prefs.remove(entry.key),
      };
      if (!success) throw StateError('Legacy setting was not saved');
    }
  }

  Future<void> reset(WorkspacePreferenceReset section) =>
      apply(const {}, resets: {section});

  /// Commit only the edits the user confirmed. A delayed read replays these
  /// operations over the stored record, including any resets.
  Future<void> apply(
    Map<String, Object?> changes, {
    Set<WorkspacePreferenceReset> resets = const {},
  }) async {
    if (_disposed) return;
    final patch = WorkspaceLayoutDefaults.validateOverrides(changes);
    final sections = Set<WorkspacePreferenceReset>.of(resets);
    if (patch.isEmpty && sections.isEmpty) return;
    WorkspaceOverrides edit(WorkspaceOverrides values) =>
        editWorkspaceOverrides(values, patch, resets: sections);
    var snapshot = edit(_overrides);
    if (!_loaded) _pending.add((loaded) => snapshot = edit(loaded));
    _overrides = snapshot;
    notifyListeners();
    if (scope == null && !isLegacy) return;
    try {
      await _ordered(() async {
        if (_readFailed) throw StateError('Workspace preferences unavailable');
        final prefs = await _open();
        await _write(prefs, snapshot);
      });
      _error = null;
    } catch (_) {
      _error = _saveError;
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
