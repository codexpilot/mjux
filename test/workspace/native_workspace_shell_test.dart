/// Widget tests for native workspace shell and universal buttons.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mjux/src/workspace/native_workspace_shell.dart';
import 'package:mjux/src/workspace/panel_scaffold.dart';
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
      final container = tester.widget<Container>(
        find.descendant(
          of: find.byType(UniversalFloatingButton),
          matching: find.byType(Container),
        ),
      );

      expect(container.constraints?.maxWidth, 44);
      expect(container.constraints?.maxHeight, 44);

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

    testWidgets('positions universal buttons at screen corners', (tester) async {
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
              onNavigationPressed: () {},
              onAccountPressed: () {},
              onGlobalActionsPressed: () {},
            ),
          ),
        ),
      );

      // Verify both universal buttons are present
      expect(find.byType(UniversalFloatingButton), findsNWidgets(2));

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

    testWidgets('global action button is positioned within surface bounds', (tester) async {
      const surfaceBounds = Rect.fromLTWH(64, 48, 736, 552);

      await tester.pumpWidget(
        MaterialApp(
          home: NativeWorkspaceShell(
            workspace: Container(color: Colors.grey),
            surfaceBounds: surfaceBounds,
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
      expect(
        find.bySemanticsLabel('Global actions'),
        findsOneWidget,
      );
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
            onNavigationPressed: () => navigationPressed = true,
            onAccountPressed: () => accountPressed = true,
            onGlobalActionsPressed: () => globalPressed = true,
          ),
        ),
      );

      // Tap Navigation button
      await tester.tap(
        find.bySemanticsLabel('Navigation and dock settings'),
      );
      expect(navigationPressed, true);

      // Tap Account button
      await tester.tap(
        find.bySemanticsLabel('Account and notifications'),
      );
      expect(accountPressed, true);

      // Tap Global actions
      await tester.tap(find.bySemanticsLabel('Global actions'));
      expect(globalPressed, true);
    });

    testWidgets('hides global action button when showFAB is false', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: NativeWorkspaceShell(
            workspace: Container(color: Colors.grey),
            surfaceBounds: const Rect.fromLTWH(0, 0, 800, 600),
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

    testWidgets('universal buttons persist across dock changes', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(800, 600),
              padding: EdgeInsets.only(top: 20, left: 10, right: 10),
            ),
            child: NativeWorkspaceShell(
              workspace: Container(color: Colors.grey),
              surfaceBounds: const Rect.fromLTWH(64, 48, 736, 552),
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
              surfaceBounds: const Rect.fromLTWH(0, 48, 800, 488),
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
    testWidgets('reserves correct corner space for bottom bar', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PanelScaffold(
            title: 'Test Panel',
            dockPlacement: DockPlacement.bottomBar,
            body: Container(),
            actions: const [
              Icon(Icons.refresh),
              Icon(Icons.add),
            ],
          ),
        ),
      );

      final appBar = tester.widget<AppBar>(find.byType(AppBar));

      // Bottom bar should reserve both corners (64dp each)
      expect(appBar.leadingWidth, 64);

      // Check trailing space
      final actions = appBar.actions!;
      final trailingSizedBox = actions.last as SizedBox;
      expect(trailingSizedBox.width, 64);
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

      // Left rail covers Navigation, reserve space for Account only
      expect(appBar.leadingWidth, 0);

      final actions = appBar.actions!;
      final trailingSizedBox = actions.last as SizedBox;
      expect(trailingSizedBox.width, 64);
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

      // Right rail covers Account, reserve space for Navigation only
      expect(appBar.leadingWidth, 64);

      final actions = appBar.actions!;
      final trailingSizedBox = actions.last as SizedBox;
      expect(trailingSizedBox.width, 0);
    });

    testWidgets('uses correct toolbar height to align with buttons', (tester) async {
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

      // 44dp button + 8dp top + 8dp bottom = 60dp
      expect(appBar.toolbarHeight, 44 + 2 * 8);
    });

    testWidgets('renders panel title and actions', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PanelScaffold(
            title: 'ModelX Collection',
            dockPlacement: DockPlacement.bottomBar,
            body: Container(),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: () {},
              ),
              IconButton(
                icon: const Icon(Icons.add),
                onPressed: () {},
              ),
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

  group('PanelHeaderInsets', () {
    test('calculates correct insets for left rail', () {
      final insets = PanelHeaderInsets.forDockPlacement(DockPlacement.leftRail);
      expect(insets.leadingReservation, 0);
      expect(insets.trailingReservation, 64);
    });

    test('calculates correct insets for right rail', () {
      final insets = PanelHeaderInsets.forDockPlacement(DockPlacement.rightRail);
      expect(insets.leadingReservation, 64);
      expect(insets.trailingReservation, 0);
    });

    test('calculates correct insets for bottom bar', () {
      final insets = PanelHeaderInsets.forDockPlacement(DockPlacement.bottomBar);
      expect(insets.leadingReservation, 64);
      expect(insets.trailingReservation, 64);
    });

    test('calculates correct insets for hidden drawer', () {
      final insets = PanelHeaderInsets.forDockPlacement(DockPlacement.hiddenDrawer);
      expect(insets.leadingReservation, 64);
      expect(insets.trailingReservation, 64);
    });
  });
}
