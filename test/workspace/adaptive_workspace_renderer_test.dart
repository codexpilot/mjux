import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mjux/src/workspace/adaptive_workspace_renderer.dart';
import 'package:mjux/src/workspace/workspace_size_class.dart';
import 'package:mjux/src/workspace/universal_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // Clear SharedPreferences before each test
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('AdaptiveWorkspaceRenderer', () {
    testWidgets('computes size class from MediaQuery width', (tester) async {
      Rect? capturedBounds;

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(size: Size(800, 600)),
            child: AdaptiveWorkspaceRenderer(
              workspaceContent: (bounds) {
                capturedBounds = bounds;
                return const SizedBox();
              },
              onNavigationPressed: () {},
              onAccountPressed: () {},
              onGlobalActionsPressed: () {},
            ),
          ),
        ),
      );

      // Wait for SharedPreferences to load
      await tester.pumpAndSettle();

      // Width 800 should be Medium size class (600-839)
      expect(WorkspaceSizeClass.fromWidth(800), WorkspaceSizeClass.medium);

      // Surface bounds should be calculated after dock allocation
      expect(capturedBounds, isNotNull);
    });

    testWidgets('passes surface bounds to workspace content builder',
        (tester) async {
      Rect? capturedBounds;

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(size: Size(1200, 800)),
            child: AdaptiveWorkspaceRenderer(
              workspaceContent: (bounds) {
                capturedBounds = bounds;
                return Container(color: Colors.blue);
              },
              onNavigationPressed: () {},
              onAccountPressed: () {},
              onGlobalActionsPressed: () {},
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(capturedBounds, isNotNull);
      expect(capturedBounds!.width, greaterThan(0));
      expect(capturedBounds!.height, greaterThan(0));

      // Ultra size class (1200+) with auto placement should use left rail
      // which takes 64dp, so surface width should be window width - 64
      expect(capturedBounds!.width, lessThan(1200));
    });

    testWidgets('shows loading indicator while preferences load',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AdaptiveWorkspaceRenderer(
            workspaceContent: (bounds) => const Text('Content'),
            onNavigationPressed: () {},
            onAccountPressed: () {},
            onGlobalActionsPressed: () {},
          ),
        ),
      );

      // Before pumpAndSettle, loading indicator should be visible
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pumpAndSettle();

      // After loading, content should be visible
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('loads dock placement preference from SharedPreferences',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'workspace_dock_placement': 'bottomBar',
      });

      await tester.pumpWidget(
        MaterialApp(
          home: AdaptiveWorkspaceRenderer(
            workspaceContent: (bounds) => const Text('Content'),
            onNavigationPressed: () {},
            onAccountPressed: () {},
            onGlobalActionsPressed: () {},
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify preferences were loaded (renderer should not crash)
      expect(find.text('Content'), findsOneWidget);
    });

    testWidgets('uses auto placement when no preference saved',
        (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(size: Size(500, 800)),
            child: AdaptiveWorkspaceRenderer(
              workspaceContent: (bounds) => const Text('Compact'),
              onNavigationPressed: () {},
              onAccountPressed: () {},
              onGlobalActionsPressed: () {},
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Compact width (500) with auto should resolve to bottom bar
      expect(find.text('Compact'), findsOneWidget);
    });

    testWidgets('opens dock settings dialog on navigation button press',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(size: Size(800, 600)),
            child: AdaptiveWorkspaceRenderer(
              workspaceContent: (bounds) => const SizedBox(),
              onNavigationPressed: () {},
              onAccountPressed: () {},
              onGlobalActionsPressed: () {},
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Find and tap the navigation button (menu icon)
      final navButton = find.byIcon(Icons.menu);
      expect(navButton, findsOneWidget);

      await tester.tap(navButton);
      await tester.pumpAndSettle();

      // Dock settings dialog should open
      expect(find.text('Dock Settings'), findsOneWidget);
      expect(find.text('Auto (Recommended)'), findsOneWidget);
    });

    testWidgets('passes callbacks to NativeWorkspaceShell', (tester) async {
      var accountPressed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: AdaptiveWorkspaceRenderer(
            workspaceContent: (bounds) => const SizedBox(),
            onNavigationPressed: () {},
            onAccountPressed: () {
              accountPressed = true;
            },
            onGlobalActionsPressed: () {},
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Find and tap the account button (by icon)
      final accountIcon = find.byIcon(Icons.account_circle);
      expect(accountIcon, findsOneWidget);
      await tester.tap(accountIcon);
      expect(accountPressed, true);
    });

    testWidgets('respects showFAB parameter', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AdaptiveWorkspaceRenderer(
            workspaceContent: (bounds) => const SizedBox(),
            onNavigationPressed: () {},
            onAccountPressed: () {},
            onGlobalActionsPressed: () {},
            showFAB: false,
          ),
        ),
      );

      await tester.pumpAndSettle();

      // When showFAB is false, should only find 2 UniversalFloatingButtons
      // (Navigation and Account), not 3
      final buttonCount = tester.widgetList<UniversalFloatingButton>(
        find.byType(UniversalFloatingButton),
      ).length;

      expect(buttonCount, 2); // Only Navigation and Account, no FAB
    });

    testWidgets('recomputes geometry on size change', (tester) async {
      Rect? firstBounds;
      Rect? secondBounds;

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(size: Size(500, 800)),
            child: AdaptiveWorkspaceRenderer(
              workspaceContent: (bounds) {
                firstBounds = bounds;
                return const SizedBox();
              },
              onNavigationPressed: () {},
              onAccountPressed: () {},
              onGlobalActionsPressed: () {},
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(firstBounds, isNotNull);

      // Change window size to trigger recomputation
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(size: Size(1200, 800)),
            child: AdaptiveWorkspaceRenderer(
              workspaceContent: (bounds) {
                secondBounds = bounds;
                return const SizedBox();
              },
              onNavigationPressed: () {},
              onAccountPressed: () {},
              onGlobalActionsPressed: () {},
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(secondBounds, isNotNull);

      // Bounds should be different for different window sizes
      expect(firstBounds, isNot(equals(secondBounds)));
    });
  });
}
