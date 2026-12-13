import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mjux/mjux.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late DockGeometry dock;
  late VoidCallback settings;
  late int navigation;
  late int account;
  late int actions;

  setUp(() {
    navigation = account = actions = 0;
    SharedPreferences.setMockInitialValues({});
  });

  Widget shell({double width = 800, bool showFab = true}) => MaterialApp(
    home: Scaffold(
      body: Align(
        child: SizedBox(
          width: width,
          child: AdaptiveWorkspaceRenderer(
            layout: (geometry, size, openSettings) {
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
}
