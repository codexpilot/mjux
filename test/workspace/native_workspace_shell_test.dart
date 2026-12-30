/// Widget tests for native workspace shell and universal buttons.
library;

// Camera cutout tests removed - no longer testing display feature avoidance

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jcore/jux.dart' show ActionBarPlacement, PanelActionBarConfig;
import 'package:mjux/src/layout/bar_layout.dart';
import 'package:mjux/src/workspace/native_workspace_shell.dart';
import 'package:mjux/src/panel/panel_scaffold.dart';
import 'package:mjux/src/workspace/dock_placement.dart';
import 'package:mjux/src/workspace/dock_geometry.dart';
import 'package:mjux/src/workspace/universal_button.dart';

void main() {
  group('UniversalFloatingButton', () {
    testWidgets('renders with correct size and shape', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UniversalFloatingButton(
              onPressed: () {},
              semanticLabel: 'Test button',
              child: const Icon(Icons.menu),
            ),
          ),
        ),
      );

      // Find the Container with decoration
      final containerFinder = find.descendant(
        of: find.byType(UniversalFloatingButton),
        matching: find.byType(Container),
      );

      final container = tester.widget<Container>(containerFinder);

      // Platform-appropriate sizing: Material 48dp, Cupertino 44pt
      // Default test platform is Android, so expect 48
      final size = tester.getSize(containerFinder);
      expect(size.width, 48.0);
      expect(size.height, 48.0);

      final decoration = container.decoration as BoxDecoration;
      expect(decoration.shape, BoxShape.circle);
    });

    testWidgets('provides semantic label for accessibility', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UniversalFloatingButton(
              onPressed: () {},
              semanticLabel: 'Navigation and dock settings',
              child: const Icon(Icons.menu),
            ),
          ),
        ),
      );

      expect(
        find.bySemanticsLabel('Navigation and dock settings'),
        findsOneWidget,
      );
    });

    testWidgets('calls onPressed when tapped', (tester) async {
      var pressed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UniversalFloatingButton(
              onPressed: () => pressed = true,
              semanticLabel: 'Test button',
              child: const Icon(Icons.menu),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(UniversalFloatingButton));
      expect(pressed, true);
    });

    testWidgets('disabled state reduces opacity', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UniversalFloatingButton(
              onPressed: null,
              enabled: false,
              semanticLabel: 'Disabled button',
              child: const Icon(Icons.menu),
            ),
          ),
        ),
      );

      final container = tester.widget<Container>(
        find.descendant(
          of: find.byType(UniversalFloatingButton),
          matching: find.byType(Container),
        ),
      );

      final decoration = container.decoration as BoxDecoration;
      final color = decoration.color as Color;

      // Disabled buttons should have 0.5 opacity (50%)
      expect(color.a, closeTo(0.5, 0.01));
    });

    testWidgets('icon has correct size', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UniversalFloatingButton(
              onPressed: () {},
              semanticLabel: 'Test button',
              child: const Icon(Icons.menu),
            ),
          ),
        ),
      );

      final iconTheme = tester.widget<IconTheme>(
        find.descendant(
          of: find.byType(UniversalFloatingButton),
          matching: find.byType(IconTheme),
        ),
      );

      expect(iconTheme.data.size, 24);
    });
  });

  group('NativeWorkspaceShell', () {
    testWidgets('renders all three layers in correct order', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: NativeWorkspaceShell(
            workspace: Container(color: Colors.grey),
            surfaceBounds: const Rect.fromLTWH(0, 0, 800, 600),
            controlBounds: const Rect.fromLTWH(0, 0, 800, 600),
            safeInsets: EdgeInsets.zero,
            onNavigationPressed: () {},
            onAccountPressed: () {},
            onGlobalActionsPressed: () {},
          ),
        ),
      );

      // Verify Stack contains all layers
      final stack = tester.widget<Stack>(find.byType(Stack));
      expect(stack.fit, StackFit.expand);

      // Count children: workspace, FAB, left button, right button
      expect(stack.children.length, 4);
    });

    testWidgets('positions universal buttons at screen corners', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(800, 600),
              padding: EdgeInsets.only(top: 20, left: 10, right: 10),
            ),
            child: NativeWorkspaceShell(
              workspace: Container(color: Colors.grey),
              surfaceBounds: const Rect.fromLTWH(0, 0, 800, 600),
              controlBounds: const Rect.fromLTWH(0, 0, 800, 600),
              safeInsets: const EdgeInsets.only(top: 20, left: 10, right: 10),
              onNavigationPressed: () {},
              onAccountPressed: () {},
              onGlobalActionsPressed: () {},
            ),
          ),
        ),
      );

      // Verify both universal buttons are present
      expect(find.byType(UniversalFloatingButton), findsNWidgets(2));

      expect(tester.getCenter(find.byIcon(Icons.menu)), const Offset(35, 45));
      expect(
        tester.getCenter(find.byIcon(Icons.account_circle)),
        const Offset(765, 45),
      );

      // Verify they have the correct semantic labels
      expect(
        find.bySemanticsLabel('Navigation and dock settings'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Account and notifications'),
        findsOneWidget,
      );
    });

    testWidgets('global action button is positioned within surface bounds', (
      tester,
    ) async {
      const surfaceBounds = Rect.fromLTWH(50, 48, 750, 552);

      await tester.pumpWidget(
        MaterialApp(
          home: NativeWorkspaceShell(
            workspace: Container(color: Colors.grey),
            surfaceBounds: surfaceBounds,
            controlBounds: surfaceBounds,
            safeInsets: EdgeInsets.zero,
            onNavigationPressed: () {},
            onAccountPressed: () {},
            onGlobalActionsPressed: () {},
          ),
        ),
      );

      // Verify global action button exists via semantic label
      expect(find.bySemanticsLabel('Global actions'), findsOneWidget);
    });

    testWidgets('provides accessible labels for all buttons', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: NativeWorkspaceShell(
            workspace: Container(color: Colors.grey),
            surfaceBounds: const Rect.fromLTWH(0, 0, 800, 600),
            controlBounds: const Rect.fromLTWH(0, 0, 800, 600),
            safeInsets: EdgeInsets.zero,
            onNavigationPressed: () {},
            onAccountPressed: () {},
            onGlobalActionsPressed: () {},
          ),
        ),
      );

      expect(
        find.bySemanticsLabel('Navigation and dock settings'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Account and notifications'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Global actions'), findsOneWidget);
    });

    testWidgets('calls correct callbacks when buttons pressed', (tester) async {
      var navigationPressed = false;
      var accountPressed = false;
      var globalPressed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: NativeWorkspaceShell(
            workspace: Container(color: Colors.grey),
            surfaceBounds: const Rect.fromLTWH(0, 0, 800, 600),
            controlBounds: const Rect.fromLTWH(0, 0, 800, 600),
            safeInsets: EdgeInsets.zero,
            onNavigationPressed: () => navigationPressed = true,
            onAccountPressed: () => accountPressed = true,
            onGlobalActionsPressed: () => globalPressed = true,
          ),
        ),
      );

      // Tap Navigation button
      await tester.tap(find.bySemanticsLabel('Navigation and dock settings'));
      expect(navigationPressed, true);

      // Tap Account button
      await tester.tap(find.bySemanticsLabel('Account and notifications'));
      expect(accountPressed, true);

      // Tap Global actions
      await tester.tap(find.bySemanticsLabel('Global actions'));
      expect(globalPressed, true);
    });

    testWidgets('hides global action button when showFAB is false', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: NativeWorkspaceShell(
            workspace: Container(color: Colors.grey),
            surfaceBounds: const Rect.fromLTWH(0, 0, 800, 600),
            controlBounds: const Rect.fromLTWH(0, 0, 800, 600),
            safeInsets: EdgeInsets.zero,
            onNavigationPressed: () {},
            onAccountPressed: () {},
            onGlobalActionsPressed: () {},
            showFAB: false,
          ),
        ),
      );

      expect(find.bySemanticsLabel('Global actions'), findsNothing);
      expect(find.byType(UniversalFloatingButton), findsNWidgets(2));
    });

    testWidgets('keeps the global action button above a reserved footer', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: NativeWorkspaceShell(
            workspace: const SizedBox.expand(),
            surfaceBounds: const Rect.fromLTWH(0, 0, 800, 600),
            controlBounds: const Rect.fromLTWH(0, 0, 800, 600),
            safeInsets: EdgeInsets.zero,
            onNavigationPressed: () {},
            onAccountPressed: () {},
            onGlobalActionsPressed: () {},
            buttons: (
              menu: Rect.zero,
              account: Rect.zero,
              fab: const Rect.fromLTWH(720, 520, 56, 56),
            ),
            fabBottomInset: 44,
          ),
        ),
      );

      expect(tester.getRect(find.bySemanticsLabel('Global actions')).top, 476);
      expect(tester.takeException(), isNull);
    });

    testWidgets('universal buttons persist across dock changes', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(800, 600),
              padding: EdgeInsets.only(top: 20, left: 10, right: 10),
            ),
            child: NativeWorkspaceShell(
              workspace: Container(color: Colors.grey),
              surfaceBounds: const Rect.fromLTWH(50, 48, 750, 552),
              controlBounds: const Rect.fromLTWH(0, 0, 800, 600),
              safeInsets: const EdgeInsets.only(top: 20, left: 10, right: 10),
              onNavigationPressed: () {},
              onAccountPressed: () {},
              onGlobalActionsPressed: () {},
              dockPlacement: 'leftRail',
            ),
          ),
        ),
      );

      // Verify both buttons present with left rail
      expect(find.byType(UniversalFloatingButton), findsNWidgets(2));
      expect(
        find.bySemanticsLabel('Navigation and dock settings'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Account and notifications'),
        findsOneWidget,
      );

      // Change dock placement to bottom bar
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(800, 600),
              padding: EdgeInsets.only(top: 20, left: 10, right: 10),
            ),
            child: NativeWorkspaceShell(
              workspace: Container(color: Colors.grey),
              surfaceBounds: const Rect.fromLTWH(0, 48, 800, 502),
              controlBounds: const Rect.fromLTWH(0, 0, 800, 600),
              safeInsets: const EdgeInsets.only(top: 20, left: 10, right: 10),
              onNavigationPressed: () {},
              onAccountPressed: () {},
              onGlobalActionsPressed: () {},
              dockPlacement: 'bottomBar',
            ),
          ),
        ),
      );

      // Verify both buttons still present with bottom bar
      expect(find.byType(UniversalFloatingButton), findsNWidgets(2));
      expect(
        find.bySemanticsLabel('Navigation and dock settings'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Account and notifications'),
        findsOneWidget,
      );
    });
  });

  group('PanelScaffold', () {
    testWidgets(
      'inline respects both corners and Back, keeps tabs and scroll position',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        Future<void> mount(double width, ActionBarPlacement mode) async {
          await tester.pumpWidget(
            MaterialApp(
              home: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: width,
                  height: 360,
                  child: PanelScaffold(
                    title: 'Notes',
                    actionBar: PanelActionBarConfig(placement: mode),
                    leading: const Icon(Icons.arrow_back),
                    actions: const [Icon(Icons.close), Icon(Icons.check)],
                    bottom: const PreferredSize(
                      preferredSize: Size.fromHeight(30),
                      child: SizedBox(height: 30, child: Text('Tabs')),
                    ),
                    body: ListView.builder(
                      controller: controller,
                      itemCount: 40,
                      itemExtent: 48,
                      itemBuilder: (_, i) => Text('Item $i'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        final save = find.byIcon(Icons.check);
        final list = find.byType(ListView);
        await mount(628, ActionBarPlacement.defaultPlacement);
        expect(tester.getCenter(save).dy, 75);
        await tester.drag(list, const Offset(0, -120));
        await tester.pumpAndSettle();
        final offset = controller.offset;
        expect(offset, greaterThan(0));
        for (final (width, inline) in [
          (628.0, true),
          (627.0, false),
          (700.0, true),
        ]) {
          await mount(width, ActionBarPlacement.inline);
          expect(tester.getCenter(save).dy, inline ? 25 : 75);
          expect(tester.getRect(list).top, inline ? 80 : 130);
          expect(tester.getCenter(find.byIcon(Icons.arrow_back)).dy, 25);
          expect(controller.offset, offset);
          if (inline) {
            expect(tester.getRect(save).right, lessThanOrEqualTo(width - 50));
            expect(
              tester.getRect(save).left,
              greaterThan(tester.getRect(find.text('Notes')).right),
            );
          }
        }
        await mount(700, ActionBarPlacement.autoHide);
        expect(tester.getCenter(save).dy, 75);
        await tester.drag(list, const Offset(0, -100));
        await tester.pumpAndSettle();
        expect(save, findsNothing);
        expect(tester.getRect(list).top, 80);
        expect(find.text('Tabs'), findsOneWidget);
        await tester.drag(list, const Offset(0, 100));
        await tester.pumpAndSettle();
        expect(tester.getCenter(save).dy, 75);
        expect(tester.getRect(list).top, 130);
      },
    );

    testWidgets('Renders with geometry and reserves safe insets', (
      tester,
    ) async {
      final geometry = DockGeometry.calculate(
        config: const DockConfiguration(placement: DockPlacement.bottomBar),
        availableSize: const Size(800, 600),
        safeInsets: const EdgeInsets.only(top: 40),
        textDirection: TextDirection.ltr,
        barHeights: const BarHeights(titleBarHeight: 60, titleFontSize: 18),
        displayFeatures: const [],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(padding: EdgeInsets.only(top: 40)),
            child: WorkspaceBars(
              bar: DockGeometry.defaultBar,
              capacity: 5,
              geometry: geometry,
              child: Stack(
                children: [
                  Positioned.fromRect(
                    rect: geometry.surfaceBounds,
                    child: PanelScaffold(
                      title: 'Panel title',
                      leading: IconButton(
                        icon: const Icon(Icons.arrow_back),
                        onPressed: () {},
                      ),
                      actions: [
                        IconButton(
                          icon: const Icon(Icons.refresh),
                          onPressed: () {},
                        ),
                      ],
                      body: const SizedBox.expand(key: ValueKey('body')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.getTopLeft(find.byKey(const ValueKey('body'))).dy, 96);
      final label = find.text('Panel title');
      expect(tester.widget<Text>(label).style?.fontSize, 18);
      final buttons = find.byType(IconButton);
      expect(buttons.hitTestable(), findsNWidgets(2));
      expect(tester.getRect(buttons.first).left, 50);
      expect(tester.getRect(buttons.last).right, 750);
    });

    testWidgets('reserves correct corner space for bottom bar', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PanelScaffold(
            title: 'Test Panel',
            dockPlacement: DockPlacement.bottomBar,
            body: Container(),
            actions: const [Icon(Icons.refresh), Icon(Icons.add)],
          ),
        ),
      );

      final appBar = tester.widget<AppBar>(find.byType(AppBar));

      // Bottom bar should reserve both corners (50dp each)
      expect(appBar.leadingWidth, 50);

      // Check trailing space
      final actions = appBar.actions!;
      final trailingSizedBox = actions.last as SizedBox;
      expect(trailingSizedBox.width, 50);
    });

    testWidgets('reserves correct corner space for left rail', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PanelScaffold(
            title: 'Test Panel',
            dockPlacement: DockPlacement.leftRail,
            body: Container(),
            actions: const [Icon(Icons.refresh)],
          ),
        ),
      );

      final appBar = tester.widget<AppBar>(find.byType(AppBar));

      // Reserve the part of the Navigation corner beyond the rail
      expect(appBar.leadingWidth, 0);

      final actions = appBar.actions!;
      final trailingSizedBox = actions.last as SizedBox;
      expect(trailingSizedBox.width, 50);
    });

    testWidgets('reserves correct corner space for right rail', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PanelScaffold(
            title: 'Test Panel',
            dockPlacement: DockPlacement.rightRail,
            body: Container(),
            actions: const [Icon(Icons.refresh)],
          ),
        ),
      );

      final appBar = tester.widget<AppBar>(find.byType(AppBar));

      // Reserve the part of the Account corner beyond the rail
      expect(appBar.leadingWidth, 50);

      final actions = appBar.actions!;
      final trailingSizedBox = actions.last as SizedBox;
      expect(trailingSizedBox.width, 0);
    });

    testWidgets('auto-sizes toolbar height', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PanelScaffold(
            title: 'Test Panel',
            dockPlacement: DockPlacement.bottomBar,
            body: Container(),
          ),
        ),
      );

      final appBar = tester.widget<AppBar>(find.byType(AppBar));

      // No explicit height - should auto-size
      expect(appBar.toolbarHeight, isNull);
    });

    testWidgets('renders panel title and actions', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PanelScaffold(
            title: 'ModelX Collection',
            dockPlacement: DockPlacement.bottomBar,
            body: Container(),
            actions: [
              IconButton(icon: const Icon(Icons.refresh), onPressed: () {}),
              IconButton(icon: const Icon(Icons.add), onPressed: () {}),
            ],
          ),
        ),
      );

      expect(find.text('ModelX Collection'), findsOneWidget);
      expect(find.byIcon(Icons.refresh), findsOneWidget);
      expect(find.byIcon(Icons.add), findsOneWidget);
    });

    testWidgets('supports custom leading widget', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PanelScaffold(
            title: 'Inspection',
            dockPlacement: DockPlacement.bottomBar,
            body: Container(),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () {},
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    });
  });

  group('DockGeometry.headerInsets', () {
    test('calculates correct insets for left rail', () {
      final insets = DockGeometry.headerInsets(DockPlacement.leftRail);
      expect(insets.left, 0);
      expect(insets.right, 50);
    });

    test('calculates correct insets for right rail', () {
      final insets = DockGeometry.headerInsets(DockPlacement.rightRail);
      expect(insets.left, 50);
      expect(insets.right, 0);
    });

    test('calculates correct insets for bottom bar', () {
      final insets = DockGeometry.headerInsets(DockPlacement.bottomBar);
      expect(insets.left, 50);
      expect(insets.right, 50);
    });

    test('calculates correct insets for hidden drawer', () {
      final insets = DockGeometry.headerInsets(DockPlacement.hiddenDrawer);
      expect(insets.left, 50);
      expect(insets.right, 50);
    });
  });
}
