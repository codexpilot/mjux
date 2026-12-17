import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mjux/mjux.dart';
import 'package:shared_preferences/shared_preferences.dart';

const sales = (appKey: 'dataset', userKey: 'u_42', workspaceKey: 'sales');
const other = (appKey: 'dataset', userKey: 'u_43', workspaceKey: 'sales');
const choices = {
  'dock': {
    'placement': 'rightRail',
    'thicknessDp': 56,
    'itemOffsetDp': -12,
    'visible': true,
  },
  'controls': {'useSafeArea': false, 'autoHideOnKeyboard': true},
  'primaryMenu': {
    'sizeDp': 48,
    'position': {
      'relative': [.02, .03],
    },
    'visible': true,
  },
  'secondaryMenu': {
    'sizeDp': 48,
    'position': {
      'relative': [.98, .03],
    },
    'visible': false,
  },
  'fab': {
    'sizeDp': 60,
    'position': {'anchor': 'bottomLeft', 'xDp': 10, 'yDp': 4},
    'visible': true,
  },
  'panelBars': {
    'titleBarHeightDp': 60,
    'toolbarHeightDp': 48,
    'titleFontSizeSp': null,
  },
};

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<WorkspaceLayoutPreferences> open([
    WorkspacePreferenceScope? scope = sales,
  ]) async {
    final controller = WorkspaceLayoutPreferences(scope: scope);
    addTearDown(controller.dispose);
    await controller.ready;
    return controller;
  }

  test(
    'round trips exactly the 18 choices and isolates app, user and workspace',
    () async {
      final first = await open();
      await first.apply({
        ...choices,
        'rules': {
          'panelBar': {'minCol': 10},
        },
        'sessionToken': 'secret',
        'draft': {'name': 'secret'},
        'obsolete': {'visible': true},
      });
      expect((await open()).overrides, choices);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), {sales.storageKey});
      expect(prefs.getString(sales.storageKey), isNot(contains('secret')));
      for (final scope in [
        other,
        (appKey: 'studio', userKey: 'u_42', workspaceKey: 'sales'),
        (appKey: 'dataset', userKey: 'u_42', workspaceKey: 'orders'),
      ]) {
        expect((await open(scope)).overrides, isEmpty);
      }
      expect((await open()).overrides, choices);
    },
  );

  test('a legacy host keeps its own keys without starting migration', () async {
    SharedPreferences.setMockInitialValues({'workspace_use_safe_area': false});
    final legacy = WorkspaceLayoutPreferences.legacy();
    addTearDown(legacy.dispose);
    await legacy.ready;
    expect(legacy.overrides['controls']!['useSafeArea'], isFalse);
    await legacy.apply({
      'dock': {'placement': 'rightRail'},
    });
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {
      'workspace_use_safe_area',
      'workspace_dock_placement',
    });
    expect(prefs.getString('workspace_dock_placement'), 'rightRail');
    await legacy.reset(WorkspacePreferenceReset.navigation);
    expect(prefs.getKeys(), isEmpty);
  });

  test(
    'migration has one owner, preserves rollback keys and cannot undo reset',
    () async {
      SharedPreferences.setMockInitialValues({
        'workspace_dock_placement': 'hiddenDrawer',
        'workspace_use_safe_area': false,
        'workspace_dock_thickness': 62.0,
        'workspace_title_height': 14.0,
        'workspace_toolbar_height': 64,
        'workspace_title_font_size': 'invalid',
      });
      final first = await open();
      expect(first.overrides, {
        'dock': {'placement': 'hiddenDrawer', 'thicknessDp': 62},
        'controls': {'useSafeArea': false},
        'panelBars': {'toolbarHeightDp': 64},
      });
      expect((await open(other)).overrides, isEmpty);
      final second = await open(other);
      await second.apply(choices);
      await first.reset(WorkspacePreferenceReset.all);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('workspace_dock_placement'), 'hiddenDrawer');
      final record = jsonDecode(
        prefs.getString(sales.storageKey)!,
      ) as Map<String, dynamic>;
      expect(record['legacyMigrated'], isTrue);
      expect(record['overrides'], isEmpty);
      expect((await open()).overrides, isEmpty);
      expect((await open(other)).overrides, choices);
    },
  );

  test(
    'position and section resets leave other explicit fields intact',
    () async {
      final controller = await open();
      await controller.apply(choices);
      await controller.apply({
        'fab': {
          'position': {
            'relative': [.1, .8],
          },
        },
      });
      expect((await open()).overrides['fab']!['position'], {
        'relative': [.1, .8],
      });
      await controller.reset(WorkspacePreferenceReset.positions);
      final restored = await open();
      for (final control in ['primaryMenu', 'secondaryMenu', 'fab']) {
        expect(restored.overrides[control]!.containsKey('position'), isFalse);
        expect(restored.overrides[control]!.containsKey('sizeDp'), isTrue);
      }
      expect(restored.overrides['dock'], choices['dock']);
      await restored.reset(WorkspacePreferenceReset.panelBars);
      await restored.reset(WorkspacePreferenceReset.secondaryMenu);
      final after = await open();
      expect(after.overrides.containsKey('panelBars'), isFalse);
      expect(after.overrides.containsKey('secondaryMenu'), isFalse);
      expect(after.overrides['controls'], choices['controls']);
    },
  );

  test(
    'corrupt and foreign documents fall back and invalid fields are isolated',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('workspace_dock_placement', 'auto');
      expect((await open()).overrides['dock']!['placement'], 'auto');
      final valid = jsonDecode(
        prefs.getString(sales.storageKey)!,
      ) as Map<String, dynamic>;
      for (final bad in [
        '{bad',
        '[]',
        jsonEncode({...valid, 'schemaVersion': 2}),
        jsonEncode({
          ...valid,
          'scope': {'userKey': 'u_43'},
        }),
      ]) {
        await prefs.setString(sales.storageKey, bad);
        expect((await open()).overrides, isEmpty);
      }
      await prefs.setString(
        sales.storageKey,
        jsonEncode({
          ...valid,
          'overrides': {
            'dock': {'placement': 'bad', 'thicknessDp': 56, 'computed': 44},
            'controls': {'autoHideOnKeyboard': 'true'},
            'primaryMenu': {
              'position': {
                'relative': [-1, 0],
              },
              'visible': false,
            },
            'panelBars': {'titleFontSizeSp': null, 'titleBarHeightDp': 300},
            'oldPanel': {'width': 12},
          },
        }),
      );
      expect((await open()).overrides, {
        'dock': {'thicknessDp': 56},
        'primaryMenu': {'visible': false},
        'panelBars': {'titleFontSizeSp': null},
      });
    },
  );

  test(
    'late read replays confirmed edits and resets over untouched saved fields',
    () async {
      final seed = await open();
      await seed.apply(choices);
      final delayed = Completer<SharedPreferences>();
      final prefs = await SharedPreferences.getInstance();
      final pending = WorkspaceLayoutPreferences(
        scope: sales,
        open: () => delayed.future,
      );
      addTearDown(pending.dispose);
      final first = pending.apply({
        'dock': {'placement': 'leftRail'},
      });
      final clear = pending.reset(WorkspacePreferenceReset.primaryMenu);
      final last = pending.apply({
        'dock': {'placement': 'auto'},
      });
      expect(pending.overrides['dock']!['placement'], 'auto');
      // A slow read has no effect on another user's workspace.
      final second = await open(other);
      await second.apply({
        'dock': {'placement': 'bottomBar'},
      });
      delayed.complete(prefs);
      await Future.wait([first, clear, last]);
      final restored = await open();
      expect(restored.overrides['dock'], {
        'placement': 'auto',
        'visible': true,
        'thicknessDp': 56,
        'itemOffsetDp': -12,
      });
      expect(restored.overrides.containsKey('primaryMenu'), isFalse);
      expect(restored.overrides['panelBars'], choices['panelBars']);
      expect(second.overrides['dock']!['placement'], 'bottomBar');
    },
  );

  test(
    'rapid edits, reset and immediate remount keep their confirmation order',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final release = Completer<SharedPreferences>();
      var opens = 0;
      final controller = WorkspaceLayoutPreferences(
        scope: sales,
        open: () async {
          opens++;
          if (opens == 2) return release.future;
          return prefs;
        },
      );
      await controller.ready;
      final a = controller.apply(choices);
      final b = controller.reset(WorkspacePreferenceReset.all);
      final c = controller.apply({
        'controls': {'useSafeArea': true},
      });
      final restarted = open();
      controller.dispose();
      release.complete(prefs);
      await Future.wait([a, b, c]);
      expect((await restarted).overrides, {
        'controls': {'useSafeArea': true},
      });
      expect(opens, 4);
    },
  );

  test(
    'a failed read cannot overwrite an existing record with incomplete edits',
    () async {
      final seed = await open();
      await seed.apply(choices);
      final broken = WorkspaceLayoutPreferences(
        scope: sales,
        open: () async => throw StateError('offline'),
      );
      addTearDown(broken.dispose);
      await broken.ready;
      expect(broken.error, contains('could not be loaded'));
      await broken.apply({
        'dock': {'placement': 'leftRail'},
      });
      expect(broken.overrides['dock']!['placement'], 'leftRail');
      expect(broken.error, contains('could not be saved'));
      expect((await open()).overrides, choices);
    },
  );

  test('a rejected write keeps the edit and a later save recovers', () async {
    final prefs = await SharedPreferences.getInstance();
    var calls = 0;
    final controller = WorkspaceLayoutPreferences(
      scope: sales,
      open: () async => ++calls == 2 ? _RejectWrites() : prefs,
    );
    addTearDown(controller.dispose);
    await controller.ready;
    await controller.apply({
      'controls': {'useSafeArea': false},
    });
    expect(controller.error, contains('could not be saved'));
    expect(controller.overrides['controls']!['useSafeArea'], isFalse);
    await controller.apply({
      'dock': {'placement': 'leftRail'},
    });
    expect(controller.error, isNull);
    expect((await open()).overrides, controller.overrides);
  });

  test('unknown owner never reads, migrates or writes on disk', () async {
    SharedPreferences.setMockInitialValues({
      'workspace_dock_placement': 'leftRail',
    });
    final controller = await open(null);
    expect(controller.overrides, isEmpty);
    await controller.apply(choices);
    expect(controller.overrides, choices);
    expect((await open(null)).overrides, isEmpty);
    expect((await SharedPreferences.getInstance()).getKeys(), {
      'workspace_dock_placement',
    });
  });
}

class _RejectWrites implements SharedPreferences {
  @override
  Future<bool> setString(String key, String value) async => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
