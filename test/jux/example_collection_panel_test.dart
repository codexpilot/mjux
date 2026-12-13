import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/jux.dart';
import 'package:mjux/mjux.dart';

void main() {
  group('ExampleCollectionPanel - Widget Integration', () {
    testWidgets('renders with initial state', (tester) async {
      final router = StateRouter();
      final handle = router.register('test.panel', {
        'selectedRecordId': null,
        'records': [
          {'i': '1', 'n': 'Record 1', 'c': 'code1'},
          {'i': '2', 'n': 'Record 2', 'c': 'code2'},
        ],
        'isLoading': false,
        'hasChanges': false,
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExampleCollectionPanel(
              router: router,
              handle: handle,
              title: 'Test Collection',
            ),
          ),
        ),
      );

      // Verify title renders
      expect(find.text('Test Collection'), findsOneWidget);

      // Verify records render
      expect(find.text('Record 1'), findsOneWidget);
      expect(find.text('Record 2'), findsOneWidget);

      // Verify no selection initially
      expect(find.byIcon(Icons.check_circle), findsNothing);
    });

    testWidgets('shows loading state', (tester) async {
      final router = StateRouter();
      final handle = router.register('test.panel', {
        'records': [],
        'isLoading': true,
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExampleCollectionPanel(
              router: router,
              handle: handle,
            ),
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('No records'), findsNothing);
    });

    testWidgets('shows empty state', (tester) async {
      final router = StateRouter();
      final handle = router.register('test.panel', {
        'records': [],
        'isLoading': false,
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExampleCollectionPanel(
              router: router,
              handle: handle,
              emptyMessage: 'No items found',
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
      expect(find.text('No items found'), findsOneWidget);
    });

    testWidgets('shows error state', (tester) async {
      final router = StateRouter();
      final handle = router.register('test.panel', {
        'records': [],
        'isLoading': false,
        'errorMessage': 'Failed to load data',
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExampleCollectionPanel(
              router: router,
              handle: handle,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(find.text('Failed to load data'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('updates UI when state changes', (tester) async {
      final router = StateRouter();
      final handle = router.register('test.panel', {
        'records': [
          {'i': '1', 'n': 'Initial Record'},
        ],
        'isLoading': false,
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExampleCollectionPanel(
              router: router,
              handle: handle,
            ),
          ),
        ),
      );

      expect(find.text('Initial Record'), findsOneWidget);

      // Update state via StateRouter
      router.notify(handle, {
        'records': [
          {'i': '1', 'n': 'Updated Record'},
          {'i': '2', 'n': 'New Record'},
        ],
      });

      await tester.pump();

      expect(find.text('Initial Record'), findsNothing);
      expect(find.text('Updated Record'), findsOneWidget);
      expect(find.text('New Record'), findsOneWidget);
    });

    testWidgets('shows selection indicator', (tester) async {
      final router = StateRouter();
      final handle = router.register('test.panel', {
        'selectedRecordId': '2',
        'records': [
          {'i': '1', 'n': 'Record 1'},
          {'i': '2', 'n': 'Record 2'},
          {'i': '3', 'n': 'Record 3'},
        ],
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExampleCollectionPanel(
              router: router,
              handle: handle,
            ),
          ),
        ),
      );

      // Should have exactly one check mark for selected record
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
    });

    testWidgets('selection changes update UI', (tester) async {
      final router = StateRouter();
      final handle = router.register('test.panel', {
        'selectedRecordId': '1',
        'records': [
          {'i': '1', 'n': 'Record 1'},
          {'i': '2', 'n': 'Record 2'},
        ],
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExampleCollectionPanel(
              router: router,
              handle: handle,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.check_circle), findsOneWidget);

      // Change selection
      router.notify(handle, {'selectedRecordId': '2'});
      await tester.pump();

      // Still one check mark (but on different record)
      expect(find.byIcon(Icons.check_circle), findsOneWidget);

      // Clear selection
      router.notify(handle, {'selectedRecordId': null});
      await tester.pump();

      expect(find.byIcon(Icons.check_circle), findsNothing);
    });

    testWidgets('shows unsaved changes badge', (tester) async {
      final router = StateRouter();
      final handle = router.register('test.panel', {
        'records': [],
        'hasChanges': false,
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExampleCollectionPanel(
              router: router,
              handle: handle,
            ),
          ),
        ),
      );

      expect(find.text('Unsaved'), findsNothing);

      // Simulate draft changes
      router.notify(handle, {'hasChanges': true});
      await tester.pump();

      expect(find.text('Unsaved'), findsOneWidget);
    });

    testWidgets('tapping record notifies StateRouter', (tester) async {
      final router = StateRouter();
      final handle = router.register('test.panel', {
        'selectedRecordId': null,
        'records': [
          {'i': '42', 'n': 'Clickable Record'},
        ],
      });

      final notifications = <Map<String, dynamic>>[];
      router.enroll<Map>(handle, (changes) {
        notifications.add(Map<String, dynamic>.from(changes));
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExampleCollectionPanel(
              router: router,
              handle: handle,
            ),
          ),
        ),
      );

      // Tap the record
      await tester.tap(find.text('Clickable Record'));
      await tester.pump();

      // Verify notification was sent
      expect(notifications.length, equals(1));
      expect(notifications[0]['selectedRecordId'], equals('42'));
    });

    testWidgets('refresh button triggers action', (tester) async {
      final router = StateRouter();
      final handle = router.register('test.panel', {
        'records': [],
      });

      final notifications = <Map<String, dynamic>>[];
      router.enroll<Map>(handle, (changes) {
        notifications.add(Map<String, dynamic>.from(changes));
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExampleCollectionPanel(
              router: router,
              handle: handle,
            ),
          ),
        ),
      );

      // Tap refresh button
      await tester.tap(find.byIcon(Icons.refresh));
      await tester.pump();

      // Verify refresh action sent
      expect(notifications.length, equals(1));
      expect(notifications[0]['action'], equals('refresh'));
    });

    testWidgets('disposes cleanly', (tester) async {
      final router = StateRouter();
      final handle = router.register('test.panel', {
        'records': [],
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExampleCollectionPanel(
              router: router,
              handle: handle,
            ),
          ),
        ),
      );

      // Remove widget
      await tester.pumpWidget(const SizedBox.shrink());

      // Verify no crash when notifying after disposal
      expect(
        () => router.notify(handle, {'records': []}),
        returnsNormally,
      );
    });

    testWidgets('multiple panels observe same state', (tester) async {
      final router = StateRouter();
      final handle = router.register('shared.panel', {
        'selectedRecordId': '1',
        'records': [
          {'i': '1', 'n': 'Shared Record'},
        ],
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                Expanded(
                  child: ExampleCollectionPanel(
                    router: router,
                    handle: handle,
                    title: 'Panel 1',
                  ),
                ),
                Expanded(
                  child: ExampleCollectionPanel(
                    router: router,
                    handle: handle,
                    title: 'Panel 2',
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      // Both panels should show the same record
      expect(find.text('Panel 1'), findsOneWidget);
      expect(find.text('Panel 2'), findsOneWidget);
      expect(find.text('Shared Record'), findsNWidgets(2));

      // Both should show selection
      expect(find.byIcon(Icons.check_circle), findsNWidgets(2));

      // Update state
      router.notify(handle, {'selectedRecordId': null});
      await tester.pump();

      // Both panels should update
      expect(find.byIcon(Icons.check_circle), findsNothing);
    });
  });

  group('ExampleCollectionPanel - Full Flow Integration', () {
    testWidgets('complete lifecycle with StateRouter', (tester) async {
      final router = StateRouter();

      // Simulate SurfaceController state
      final handle = router.register('app.workspace.surface', {
        'selectedRecordId': null,
        'records': <Map<String, dynamic>>[],
        'isLoading': true,
        'hasChanges': false,
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExampleCollectionPanel(
              router: router,
              handle: handle,
            ),
          ),
        ),
      );

      // Initial: Loading
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Load complete
      router.notify(handle, {
        'isLoading': false,
        'records': [
          {'i': '1', 'n': 'Alice', 'c': 'alice'},
          {'i': '2', 'n': 'Bob', 'c': 'bob'},
        ],
      });
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('Bob'), findsOneWidget);

      // User taps Alice
      await tester.tap(find.text('Alice'));
      await tester.pump();

      // Simulate controller responding to selection
      router.notify(handle, {'selectedRecordId': '1'});
      await tester.pump();

      expect(find.byIcon(Icons.check_circle), findsOneWidget);

      // Simulate starting edit
      router.notify(handle, {'hasChanges': true});
      await tester.pump();

      expect(find.text('Unsaved'), findsOneWidget);

      // Simulate save
      router.notify(handle, {'hasChanges': false});
      await tester.pump();

      expect(find.text('Unsaved'), findsNothing);
    });
  });
}
