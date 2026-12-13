/// Full-stack integration tests for StateRouter + AbstractRenderer + Flutter.
///
/// These tests verify the complete architecture working end-to-end:
/// - StateRouter → AbstractRenderer → Flutter UI
/// - User interactions → State updates → UI rebuilds
/// - Multiple panels observing same state
/// - Full lifecycle with real Flutter widgets
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/jux.dart';
import 'package:mjux/mjux.dart';

/// Simple test panel using AbstractRenderer
class TestPanel extends StatefulWidget {
  const TestPanel({
    super.key,
    required this.router,
    required this.handle,
    this.onTap,
  });

  final StateRouter router;
  final StateHandle handle;
  final VoidCallback? onTap;

  @override
  State<TestPanel> createState() => _TestPanelState();
}

class _TestPanelState extends State<TestPanel> with AbstractRenderer {
  String _value = '';
  int _counter = 0;

  @override
  void initState() {
    super.initState();
    enrollRenderer(widget.router, widget.handle);
  }

  @override
  void dispose() {
    disposeRenderer();
    super.dispose();
  }

  @override
  void onInitialState(Map<String, dynamic> state) {
    _value = state['value']?.toString() ?? '';
    _counter = state['counter'] as int? ?? 0;
  }

  @override
  void onStateChange(Map<String, dynamic> changes) {
    setState(() {
      if (changes.containsKey('value')) {
        _value = changes['value']?.toString() ?? '';
      }
      if (changes.containsKey('counter')) {
        _counter = changes['counter'] as int? ?? 0;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      child: InkWell(
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Value: $_value', key: const Key('value')),
              Text('Counter: $_counter', key: const Key('counter')),
            ],
          ),
        ),
      ),
    );
  }
}

void main() {
  group('Full Stack Integration - StateRouter + AbstractRenderer + Flutter', () {
    testWidgets('complete flow: register → enroll → notify → UI update',
        (tester) async {
      final router = StateRouter();
      final handle = router.register('test', {
        'value': 'initial',
        'counter': 0,
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TestPanel(
              router: router,
              handle: handle,
            ),
          ),
        ),
      );

      // Verify initial state rendered
      expect(find.text('Value: initial'), findsOneWidget);
      expect(find.text('Counter: 0'), findsOneWidget);

      // Update state via StateRouter
      router.notify(handle, {'value': 'updated'});
      await tester.pump();

      // Verify UI updated
      expect(find.text('Value: updated'), findsOneWidget);
      expect(find.text('Counter: 0'), findsOneWidget);

      // Update counter
      router.notify(handle, {'counter': 42});
      await tester.pump();

      // Verify both fields
      expect(find.text('Value: updated'), findsOneWidget);
      expect(find.text('Counter: 42'), findsOneWidget);
    });

    testWidgets('user interaction → state update → UI update', (tester) async {
      final router = StateRouter();
      final handle = router.register('interactive', {
        'value': 'initial',
        'counter': 0,
      });

      var tapCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TestPanel(
              router: router,
              handle: handle,
              onTap: () {
                tapCount++;
                router.notify(handle, {'counter': tapCount});
              },
            ),
          ),
        ),
      );

      expect(find.text('Counter: 0'), findsOneWidget);

      // Simulate user taps
      await tester.tap(find.byKey(const Key('counter')));
      await tester.pump();

      expect(find.text('Counter: 1'), findsOneWidget);

      await tester.tap(find.byKey(const Key('counter')));
      await tester.pump();

      expect(find.text('Counter: 2'), findsOneWidget);

      await tester.tap(find.byKey(const Key('counter')));
      await tester.pump();

      expect(find.text('Counter: 3'), findsOneWidget);
    });

    testWidgets('multiple panels observe same state', (tester) async {
      final router = StateRouter();
      final handle = router.register('shared', {
        'value': 'shared',
        'counter': 0,
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                Expanded(
                  child: TestPanel(
                    key: const Key('panel1'),
                    router: router,
                    handle: handle,
                  ),
                ),
                Expanded(
                  child: TestPanel(
                    key: const Key('panel2'),
                    router: router,
                    handle: handle,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      // Both panels should show initial state
      expect(find.text('Value: shared'), findsNWidgets(2));
      expect(find.text('Counter: 0'), findsNWidgets(2));

      // Update shared state
      router.notify(handle, {'counter': 99});
      await tester.pump();

      // Both panels should update
      expect(find.text('Counter: 99'), findsNWidgets(2));

      // Update value
      router.notify(handle, {'value': 'synchronized'});
      await tester.pump();

      // Both panels should stay synchronized
      expect(find.text('Value: synchronized'), findsNWidgets(2));
      expect(find.text('Counter: 99'), findsNWidgets(2));
    });

    testWidgets('panel disposal stops notifications', (tester) async {
      final router = StateRouter();
      final handle = router.register('disposal', {'value': 'initial'});

      final notifications = <String>[];
      router.enroll<Map>(handle, (changes) {
        if (changes.containsKey('value')) {
          notifications.add(changes['value'].toString());
        }
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TestPanel(
              router: router,
              handle: handle,
            ),
          ),
        ),
      );

      expect(find.text('Value: initial'), findsOneWidget);

      // Update state - panel should update
      router.notify(handle, {'value': 'updated'});
      await tester.pump();

      expect(find.text('Value: updated'), findsOneWidget);
      expect(notifications, equals(['updated']));

      // Dispose panel by replacing widget tree
      await tester.pumpWidget(const SizedBox.shrink());

      // Notify again - no crash should occur
      expect(
        () => router.notify(handle, {'value': 'after_disposal'}),
        returnsNormally,
      );

      // Tracking observer still receives (panel observer was removed)
      expect(notifications, equals(['updated', 'after_disposal']));
    });

    testWidgets('rapid state updates trigger efficient rebuilds',
        (tester) async {
      final router = StateRouter();
      final handle = router.register('rapid', {'counter': 0});

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TestPanel(
              router: router,
              handle: handle,
            ),
          ),
        ),
      );

      expect(find.text('Counter: 0'), findsOneWidget);

      // Send 10 rapid updates
      for (var i = 1; i <= 10; i++) {
        router.notify(handle, {'counter': i});
      }

      // Single pump should show final state
      await tester.pump();

      expect(find.text('Counter: 10'), findsOneWidget);
    });

    testWidgets('sparse updates only change affected fields', (tester) async {
      final router = StateRouter();
      final handle = router.register('sparse', {
        'value': 'initial',
        'counter': 0,
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TestPanel(
              router: router,
              handle: handle,
            ),
          ),
        ),
      );

      expect(find.text('Value: initial'), findsOneWidget);
      expect(find.text('Counter: 0'), findsOneWidget);

      // Update only counter (sparse update)
      router.notify(handle, {'counter': 1});
      await tester.pump();

      // Value unchanged, counter updated
      expect(find.text('Value: initial'), findsOneWidget);
      expect(find.text('Counter: 1'), findsOneWidget);

      // Update only value
      router.notify(handle, {'value': 'changed'});
      await tester.pump();

      // Counter unchanged, value updated
      expect(find.text('Value: changed'), findsOneWidget);
      expect(find.text('Counter: 1'), findsOneWidget);
    });
  });

  group('Full Stack Integration - ExampleCollectionPanel', () {
    testWidgets('complete user workflow with ExampleCollectionPanel',
        (tester) async {
      final router = StateRouter();
      final handle = router.register('workflow', {
        'selectedRecordId': null,
        'records': <Map<String, dynamic>>[
          {'i': '1', 'n': 'Alice', 'c': 'alice'},
          {'i': '2', 'n': 'Bob', 'c': 'bob'},
          {'i': '3', 'n': 'Charlie', 'c': 'charlie'},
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
              title: 'Team',
            ),
          ),
        ),
      );

      // Initial: All records visible, none selected
      expect(find.text('Team'), findsOneWidget);
      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('Bob'), findsOneWidget);
      expect(find.text('Charlie'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsNothing);

      // User taps Alice
      await tester.tap(find.text('Alice'));
      await tester.pump();

      // Simulate controller responding to selection
      router.notify(handle, {'selectedRecordId': '1'});
      await tester.pump();

      // Alice selected
      expect(find.byIcon(Icons.check_circle), findsOneWidget);

      // User starts editing (simulate)
      router.notify(handle, {'hasChanges': true});
      await tester.pump();

      // Unsaved badge appears
      expect(find.text('Unsaved'), findsOneWidget);

      // User switches selection while editing
      await tester.tap(find.text('Bob'));
      await tester.pump();

      router.notify(handle, {
        'selectedRecordId': '2',
        'hasChanges': false, // Controller clears draft
      });
      await tester.pump();

      // Bob selected, no unsaved changes
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.text('Unsaved'), findsNothing);

      // User saves
      router.notify(handle, {'hasChanges': false});
      await tester.pump();

      expect(find.text('Unsaved'), findsNothing);
    });

    testWidgets('loading → data → empty → error states', (tester) async {
      final router = StateRouter();
      final handle = router.register('states', {
        'records': <Map<String, dynamic>>[],
        'isLoading': true,
        'errorMessage': null,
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

      // Loading state
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Load complete with data
      router.notify(handle, {
        'isLoading': false,
        'records': [
          {'i': '1', 'n': 'Item 1'},
        ],
      });
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Item 1'), findsOneWidget);

      // Clear to empty
      router.notify(handle, {'records': <Map<String, dynamic>>[]});
      await tester.pump();

      expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
      expect(find.text('No records'), findsOneWidget);

      // Error state
      router.notify(handle, {'errorMessage': 'Network error'});
      await tester.pump();

      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(find.text('Network error'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  group('Full Stack Integration - Performance', () {
    testWidgets('handles 100 records efficiently', (tester) async {
      final router = StateRouter();

      // Generate 100 records
      final records = List.generate(
        100,
        (i) => {'i': '$i', 'n': 'Record $i', 'c': 'code$i'},
      );

      final handle = router.register('large', {
        'selectedRecordId': null,
        'records': records,
        'isLoading': false,
      });

      final stopwatch = Stopwatch()..start();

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

      stopwatch.stop();

      // Should render within reasonable time (< 100ms typical)
      expect(stopwatch.elapsedMilliseconds, lessThan(500));

      // Verify first and last records visible (requires scrolling)
      expect(find.text('Record 0'), findsOneWidget);

      // Scroll to end
      await tester.drag(
        find.byType(ListView),
        const Offset(0, -10000),
      );
      await tester.pumpAndSettle();

      expect(find.text('Record 99'), findsOneWidget);
    });

    testWidgets('state updates remain efficient under rapid changes',
        (tester) async {
      final router = StateRouter();
      final handle = router.register('performance', {
        'counter': 0,
        'records': <Map<String, dynamic>>[],
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TestPanel(
              router: router,
              handle: handle,
            ),
          ),
        ),
      );

      final stopwatch = Stopwatch()..start();

      // 100 rapid updates
      for (var i = 1; i <= 100; i++) {
        router.notify(handle, {'counter': i});
      }

      await tester.pump();
      stopwatch.stop();

      // Should complete quickly (< 50ms typical)
      expect(stopwatch.elapsedMilliseconds, lessThan(200));

      // Final state correct
      expect(find.text('Counter: 100'), findsOneWidget);
    });
  });
}
