import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mjux/mjux.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Widget wrap(BuildContext context, Widget child) => Center(child: child);

  test(
    'registry validates roles, control IDs and shared workspace overrides',
    () {
      for (final (role, type) in [
        (RendererRole.app, 1),
        (RendererRole.surface, 10000),
        (RendererRole.panel, 1000),
        (RendererRole.control, 100000),
        (RendererRole.control, 'missing'),
      ]) {
        expect(
          () => RendererRegistry([(role, type, wrap)]),
          throwsFormatException,
        );
      }
      expect(
        () => RendererRegistry([
          (RendererRole.workspace, 1, wrap),
          (RendererRole.workspace, 2, wrap),
        ]),
        throwsFormatException,
      );
    },
  );

  testWidgets('the same adaptive registration handles either workspace ID', (
    tester,
  ) async {
    final registry = RendererRegistry([(RendererRole.workspace, 2, wrap)]);
    await tester.pumpWidget(
      registry.render(RendererRole.workspace, 1, const SizedBox()),
    );
    expect(find.byType(Center), findsOneWidget);
  });

  testWidgets('explicit dock choices persist and move one live editor', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferences = WorkspaceLayoutPreferences(
      scope: (appKey: 'test', userKey: 'u_1', workspaceKey: 'sales'),
    );
    addTearDown(preferences.dispose);
    late DockGeometry dock;
    late VoidCallback settings;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdaptiveWorkspaceRenderer(
            preferenceController: preferences,
            accountButton: const Icon(Icons.account_circle),
            onNavigationPressed: () => settings(),
            onGlobalActionsPressed: () {},
            layout: (geometry, size, openSettings, _, _) {
              dock = geometry;
              settings = openSettings;
              return Stack(
                children: [
                  Positioned.fromRect(
                    rect: geometry.surfaceBounds,
                    child: const TextField(),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(dock.resolvedPlacement, DockPlacement.leftRail);
    await tester.enterText(find.byType(TextField), 'Draft');
    final controller = tester
        .widget<EditableText>(find.byType(EditableText))
        .controller;
    final prefs = await SharedPreferences.getInstance();
    for (final (label, placement) in [
      ('Right Rail', DockPlacement.rightRail),
      ('Bottom Bar', DockPlacement.bottomBar),
      ('Hidden Drawer', DockPlacement.hiddenDrawer),
      ('Left Rail', DockPlacement.leftRail),
      ('Auto (Recommended)', DockPlacement.auto),
    ]) {
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(prefs.containsKey('workspace_dock_placement'), isFalse);
      final saved = WorkspaceLayoutPreferences(scope: preferences.scope);
      await saved.ready;
      expect(
        const WorkspaceLayoutDefaults()
            .withOverrides(saved.overrides)
            .visiblePlacement,
        placement,
      );
      saved.dispose();
      expect(
        dock.resolvedPlacement,
        placement == DockPlacement.auto ? DockPlacement.leftRail : placement,
      );
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller,
        same(controller),
      );
      expect(controller.text, 'Draft');
    }
  });
}
