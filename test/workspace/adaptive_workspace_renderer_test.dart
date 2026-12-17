import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/jcore.dart' as jux;
import 'package:material_ui/material_ui.dart';
import 'package:mjux/mjux.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late DockGeometry dock;
  late VoidCallback settings;
  late int navigation;
  late int account;
  late int actions;
  WorkspaceLayoutPreferences? preferences;

  setUp(() {
    navigation = account = actions = 0;
    SharedPreferences.setMockInitialValues({});
    preferences = null;
    addTearDown(() => preferences?.dispose());
  });

  Widget shell({
    double width = 800,
    bool showFab = true,
    jux.WorkspaceBar? bar,
  }) => MaterialApp(
    home: Scaffold(
      body: Align(
        child: SizedBox(
          width: width,
          child: AdaptiveWorkspaceRenderer(
            bar: bar,
            preferenceController: preferences ??= WorkspaceLayoutPreferences(
              scope: (appKey: 'test', userKey: 'u_1', workspaceKey: 'sales'),
            ),
            layout: (geometry, size, openSettings, _, _) {
              dock = geometry;
              settings = openSettings;
              return const Text('Content');
            },
            onNavigationPressed: () => navigation++,
            accountButton: IconButton(
              icon: const Icon(Icons.account_circle),
              onPressed: () => account++,
            ),
            onGlobalActionsPressed: () => actions++,
            showFAB: showFab,
          ),
        ),
      ),
    ),
  );

  testWidgets('uses the actual pane width inside a wider window', (
    tester,
  ) async {
    await tester.pumpWidget(shell(width: 500));
    await tester.pumpAndSettle();
    expect(dock.resolvedPlacement, DockPlacement.bottomBar);
    expect(dock.surfaceBounds.width, 500);
  });

  testWidgets('a rail reserves its own width and the opposite corner', (
    tester,
  ) async {
    await tester.pumpWidget(shell());
    await tester.pumpAndSettle();
    expect(dock.resolvedPlacement, DockPlacement.leftRail);
    expect(dock.surfaceBounds.width, 800 - kDockSize);
    expect(dock.cornerReservations.right, kCornerReservation);
  });

  testWidgets('mounts content immediately while reading preferences', (
    tester,
  ) async {
    await tester.pumpWidget(shell());
    expect(find.text('Content'), findsOneWidget);
    final content = tester.element(find.text('Content'));
    await tester.pumpAndSettle();
    expect(tester.element(find.text('Content')), same(content));
  });

  testWidgets(
    'switching owners detaches a late read from a mounted workspace',
    (tester) async {
      final wait = Completer<SharedPreferences>();
      final old = WorkspaceLayoutPreferences(
        scope: (appKey: 'test', userKey: 'u_1', workspaceKey: 'sales'),
        open: () => wait.future,
      );
      addTearDown(old.dispose);
      preferences = old;
      await tester.pumpWidget(shell());
      expect(find.text('Content'), findsOneWidget);
      preferences = WorkspaceLayoutPreferences(
        scope: (appKey: 'test', userKey: 'u_2', workspaceKey: 'sales'),
      );
      await tester.pumpWidget(shell());
      await tester.pumpAndSettle();
      await preferences!.apply({
        'dock': {'placement': 'bottomBar'},
      });
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('workspace_dock_placement', 'rightRail');
      wait.complete(prefs);
      await tester.pumpAndSettle();
      expect(old.overrides['dock']!['placement'], 'rightRail');
      expect(dock.resolvedPlacement, DockPlacement.bottomBar);
    },
  );

  testWidgets('storage failure shows a warning and keeps the active choice', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    var opens = 0;
    preferences = WorkspaceLayoutPreferences(
      scope: (appKey: 'test', userKey: 'u_1', workspaceKey: 'sales'),
      open: () async {
        if (++opens > 1) throw StateError('no space');
        return prefs;
      },
    );
    await tester.pumpWidget(shell());
    await tester.pumpAndSettle();
    await preferences!.apply({
      'dock': {'placement': 'rightRail'},
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('could not be saved'), findsOneWidget);
    expect(dock.resolvedPlacement, DockPlacement.rightRail);
  });

  testWidgets('applies a saved placement', (tester) async {
    SharedPreferences.setMockInitialValues({
      'workspace_dock_placement': 'rightRail',
    });
    await tester.pumpWidget(shell());
    await tester.pumpAndSettle();
    expect(dock.resolvedPlacement, DockPlacement.rightRail);
  });

  testWidgets('falls back to automatic placement for an invalid preference', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'workspace_dock_placement': 'invalid',
    });
    await tester.pumpWidget(shell(width: 450));
    await tester.pumpAndSettle();
    expect(dock.resolvedPlacement, DockPlacement.bottomBar);
  });

  testWidgets('menu invokes navigation and the host can open settings', (
    tester,
  ) async {
    await tester.pumpWidget(shell());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    expect(navigation, 1);
    expect(find.text('Dock Settings'), findsNothing);
    settings();
    await tester.pumpAndSettle();
    expect(find.text('Dock Settings'), findsOneWidget);
    expect(find.text('Auto (Recommended)'), findsOneWidget);
  });

  testWidgets('account and global actions go to their separate callbacks', (
    tester,
  ) async {
    await tester.pumpWidget(shell());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.account_circle));
    await tester.tap(find.byIcon(Icons.apps));
    expect(account, 1);
    expect(actions, 1);
    expect(navigation, 0);
  });

  testWidgets(
    'the launcher can be hidden independently of the corner buttons',
    (tester) async {
      await tester.pumpWidget(shell(showFab: false));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.apps), findsNothing);
      expect(find.byIcon(Icons.menu), findsOneWidget);
      expect(find.byIcon(Icons.account_circle), findsOneWidget);
    },
  );

  testWidgets('recomputes dock geometry in both directions at 600 dp', (
    tester,
  ) async {
    for (final width in [599.0, 600.0, 599.0]) {
      await tester.pumpWidget(shell(width: width));
      await tester.pumpAndSettle();
      expect(
        dock.resolvedPlacement,
        width < 600 ? DockPlacement.bottomBar : DockPlacement.leftRail,
      );
    }
  });

  testWidgets(
    'a saved right rail falls back through 375 and returns without a preference write',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'workspace_dock_placement': 'rightRail',
      });
      final prefs = await SharedPreferences.getInstance();
      for (final width in [390.0, 375.0, 320.0, 375.01]) {
        await tester.pumpWidget(shell(width: width));
        await tester.pumpAndSettle();
        final rail = width > 375;
        expect(
          dock.resolvedPlacement,
          rail ? DockPlacement.rightRail : DockPlacement.bottomBar,
        );
        expect(
          dock.surfaceBounds.width,
          closeTo(rail ? width - 50 : width, 0.000001),
        );
        expect(dock.dockHeight, rail ? 0 : 50);
        expect(prefs.getString('workspace_dock_placement'), 'rightRail');
      }
    },
  );

  testWidgets(
    'settings disable rails and respond to embedded width changes while open',
    (tester) async {
      final bar = jux.WorkspaceBar(minWidthForSideDock: 410);
      await tester.pumpWidget(shell(width: 410, bar: bar));
      await tester.pumpAndSettle();
      settings();
      await tester.pumpAndSettle();
      RadioListTile<DockPlacement> tile(String label) => tester.widget(
        find.widgetWithText(RadioListTile<DockPlacement>, label),
      );
      expect(find.textContaining('wider than 410 dp'), findsOneWidget);
      expect(tile('Left Rail').enabled, isFalse);
      expect(tile('Right Rail').enabled, isFalse);
      await tester.pumpWidget(shell(width: 411, bar: bar));
      await tester.pumpAndSettle();
      expect(tile('Left Rail').enabled, isTrue);
      await tester.ensureVisible(find.text('Left Rail'));
      await tester.tap(find.text('Left Rail'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(shell(width: 400, bar: bar));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Apply'))
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(dock.resolvedPlacement, DockPlacement.bottomBar);
    },
  );

  test('custom span controls the dock, safe bounds, uncovered corners and the Auto rail threshold', () {
    final bar = jux.WorkspaceBar.fromJson({
      'minWidthForSideDock': 650,
      'dock': {'span': '47.5'},
    });
    const safe = EdgeInsets.fromLTRB(8, 16, 12, 24);
    DockGeometry geometry(double width) => DockGeometry.calculate(
      availableSize: Size(width, 640),
      safeInsets: safe,
      textDirection: TextDirection.rtl,
      config: const DockConfiguration(),
      bar: bar,
    );
    final bottom = geometry(650);
    expect(bottom.dockHeight, 47.5);
    expect(bottom.surfaceBounds, const Rect.fromLTWH(8, 16, 630, 552.5));
    expect(bottom.getDockBounds(), const Rect.fromLTWH(8, 568.5, 630, 47.5));
    final rail = geometry(660);
    expect(rail.resolvedPlacement, DockPlacement.rightRail);
    expect(
      rail.cornerReservations,
      const EdgeInsets.only(left: 50, right: 2.5),
    );
    expect(rail.surfaceBounds, const Rect.fromLTWH(8, 16, 592.5, 600));
    expect(rail.getDockBounds(), const Rect.fromLTWH(600.5, 16, 47.5, 600));
  });
}
