import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/jux.dart' show WorkspaceBar;
import 'package:material_ui/material_ui.dart';
import 'package:mjux/mjux.dart';
import 'package:mjux/src/workspace/workspace_configuration_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const scope = (appKey: 'dataset', userKey: '0', workspaceKey: 'sales');
  late WorkspaceLayoutPreferences preferences;
  late int confirmations;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    confirmations = 0;
    preferences = WorkspaceLayoutPreferences(scope: scope);
    await preferences.ready;
    addTearDown(preferences.dispose);
  });

  Future<void> mount(
    WidgetTester t, {
    WorkspaceLayoutPreferences? controller,
    WorkspaceLayoutDefaults defaults = const WorkspaceLayoutDefaults(),
  }) async {
    await t.pumpWidget(
      MaterialApp(
        home: WorkspaceConfigurationPage(
          title: 'Sales',
          channel: 'Retail',
          bar: WorkspaceBar(),
          defaults: defaults,
          preferences: controller ?? preferences,
          onConfirm: () => confirmations++,
          onCancel: () {},
          onSignOut: () {},
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String label) async {
    final target = find.text(label).last;
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
  }

  Future<void> enter(WidgetTester t, String label, String value) async {
    final field = find.widgetWithText(TextField, label).last;
    await t.ensureVisible(field);
    await t.pumpAndSettle();
    await t.enterText(field, value);
    await t.pumpAndSettle();
  }

  testWidgets('all 18 edits stay in the draft and hidden dock keeps its edge', (
    t,
  ) async {
    await mount(
      t,
      defaults: const WorkspaceLayoutDefaults(
        barHeights: BarHeights(titleFontSize: 19),
      ),
    );
    await tap(t, 'Dock');
    await tap(t, 'Right');
    await tap(t, 'Show dock');
    await enter(t, 'Dock thickness', '62');
    await enter(t, 'Item offset', '-17.5');
    await tap(t, 'Dock');
    await tap(t, 'Controls');
    await tap(t, 'Safe Area');
    await tap(t, 'Auto-hide with keyboard');
    await tap(t, 'Controls');
    for (final label in [
      'Primary menu',
      'Secondary menu',
      'Global action button',
    ]) {
      await tap(t, label);
      await tap(t, 'Show button');
      await enter(t, 'Button size', '52');
      if (label == 'Primary menu') {
        await tap(t, 'Top left');
        await tap(t, 'Relative');
        await enter(t, 'Horizontal', '1.01');
        expect(find.text('Enter 0–1'), findsOneWidget);
        await enter(t, 'Horizontal', '0.2');
        await enter(t, 'Vertical', '0.8');
      } else {
        await enter(t, 'Horizontal', '11');
      }
      await tap(t, label);
    }
    await tap(t, 'Panel bars');
    await enter(t, 'Title bar height', '42');
    await enter(t, 'Toolbar height', '56');
    await tap(t, 'Theme');
    expect(preferences.overrides, isEmpty);
    await tap(t, 'Open workspace');
    expect(confirmations, 1);
    expect(preferences.overrides, {
      'dock': {
        'placement': 'rightRail',
        'visible': false,
        'thicknessDp': 62,
        'itemOffsetDp': -17.5,
      },
      'controls': {'autoHideOnKeyboard': true, 'useSafeArea': false},
      'primaryMenu': {
        'visible': false,
        'sizeDp': 52,
        'position': {
          'relative': [0.2, 0.8],
        },
      },
      'secondaryMenu': {
        'visible': false,
        'sizeDp': 52,
        'position': {'anchor': 'topRight', 'xDp': 11, 'yDp': 3},
      },
      'fab': {
        'visible': false,
        'sizeDp': 52,
        'position': {'anchor': 'bottomRight', 'xDp': 11, 'yDp': 16},
      },
      'panelBars': {
        'titleBarHeightDp': 42,
        'toolbarHeightDp': 56,
        'titleFontSizeSp': null,
      },
    });
  });

  testWidgets(
    'resets are selective, reversible and keep live defaults inherited',
    (t) async {
      await preferences.apply({
        'dock': {'placement': 'leftRail', 'visible': false},
        'primaryMenu': {
          'position': {
            'relative': [.5, .3],
          },
          'sizeDp': 60,
        },
        'panelBars': {'titleFontSizeSp': null, 'toolbarHeightDp': 72},
      });
      final original = preferences.overrides;
      await mount(t);
      await tap(t, 'Reset all');
      expect(find.text('Auto · 50 dp'), findsOneWidget);
      await tap(t, 'My saved layout');
      expect(find.text('Hidden · Left'), findsOneWidget);
      await tap(t, 'Reset positions');
      await tap(t, 'Dock');
      await tap(t, 'Reset section');
      await tap(t, 'Dock');
      await tap(t, 'Panel bars');
      final reset = find.byTooltip('Reset Toolbar height');
      await t.ensureVisible(reset);
      await t.tap(reset);
      await t.pumpAndSettle();
      await mount(
        t,
        defaults: const WorkspaceLayoutDefaults(
          barHeights: BarHeights(toolbarHeight: 61, titleFontSize: 18),
        ),
      );
      expect(find.text('61'), findsOneWidget);
      expect(preferences.overrides, original);
      await tap(t, 'Open workspace');
      expect(preferences.overrides, {
        'primaryMenu': {'sizeDp': 60},
        'panelBars': {'titleFontSizeSp': null},
      });
    },
  );

  testWidgets('unavailable storage warns and keeps confirmed edits in memory', (
    t,
  ) async {
    final failed = WorkspaceLayoutPreferences(
      scope: scope,
      open: () async => throw StateError('Storage unavailable'),
    );
    addTearDown(failed.dispose);
    await failed.ready;
    await mount(t, controller: failed);
    expect(find.textContaining('could not be loaded'), findsOneWidget);
    await tap(t, 'Controls');
    await tap(t, 'Safe Area');
    await tap(t, 'Open workspace');
    expect(confirmations, 1);
    expect(failed.overrides, {
      'controls': {'useSafeArea': false},
    });
    expect(failed.error, contains('could not be saved'));
  });
}
