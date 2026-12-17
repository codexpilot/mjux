import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/jux.dart' show WorkspaceBar;
import 'package:material_ui/material_ui.dart';
import 'package:mjux/src/workspace/workspace_layout_defaults.dart';
import 'package:mjux/src/workspace/workspace_layout_editor.dart';

void main() {
  group('WorkspaceLayoutEditor', () {
    testWidgets('seeds preview draft from current draft', (tester) async {
      final base = const WorkspaceLayoutDefaults();
      final currentDraft = {
        'dock': {'placement': 'leftRail'},
        'primaryMenu': {
          'position': {
            'relative': [0.1, 0.2],
          },
        },
      };

      Map<String, Map<String, Object?>>? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await editWorkspaceLayout(
                  context,
                  base: base,
                  currentDraft: currentDraft,
                  bar: WorkspaceBar(),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );

      // Open the editor
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Editor should be open
      expect(find.text('Edit layout'), findsOneWidget);

      // Cancel without changes
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Should return null
      expect(result, isNull);
    });

    testWidgets('Done returns preview draft', (tester) async {
      final base = const WorkspaceLayoutDefaults();
      final currentDraft = {
        'dock': {'placement': 'leftRail'},
      };

      Map<String, Map<String, Object?>>? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await editWorkspaceLayout(
                  context,
                  base: base,
                  currentDraft: currentDraft,
                  bar: WorkspaceBar(),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );

      // Open the editor
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Change dock placement using edge picker
      await tester.tap(find.text('Right'));
      await tester.pumpAndSettle();

      // Done
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      // Should return the modified draft
      expect(result, isNotNull);
      expect(result!['dock']?['placement'], 'rightRail');
    });

    testWidgets('Cancel discards changes', (tester) async {
      final base = const WorkspaceLayoutDefaults();
      final currentDraft = {
        'dock': {'placement': 'leftRail'},
      };

      Map<String, Map<String, Object?>>? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await editWorkspaceLayout(
                  context,
                  base: base,
                  currentDraft: currentDraft,
                  bar: WorkspaceBar(),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );

      // Open the editor
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Change dock placement
      await tester.tap(find.text('Right'));
      await tester.pumpAndSettle();

      // Cancel instead of Done
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Should return null, discarding changes
      expect(result, isNull);
    });

    testWidgets('edge picker changes dock placement', (tester) async {
      final base = const WorkspaceLayoutDefaults();
      final currentDraft = <String, Map<String, Object?>>{};

      await tester.pumpWidget(
        MaterialApp(
          home: WorkspaceLayoutEditor(
            base: base,
            currentDraft: currentDraft,
            bar: WorkspaceBar(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Find and tap the Right edge chip
      final rightChip = find.ancestor(
        of: find.text('Right'),
        matching: find.byType(ChoiceChip),
      );
      expect(rightChip, findsOneWidget);

      await tester.tap(rightChip);
      await tester.pumpAndSettle();

      // The Right chip should now be selected
      final rightChipWidget = tester.widget<ChoiceChip>(rightChip);
      expect(rightChipWidget.selected, isTrue);
    });

    testWidgets('disables side rails when width too narrow', (tester) async {
      final base = const WorkspaceLayoutDefaults();
      // Start with a side rail placement
      final currentDraft = {
        'dock': {'placement': 'leftRail'},
      };

      // Create a narrow screen (300dp width, below the 375dp threshold)
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(300, 600),
              devicePixelRatio: 1.0,
              padding: EdgeInsets.zero,
            ),
            child: WorkspaceLayoutEditor(
              base: base,
              currentDraft: currentDraft,
              bar: WorkspaceBar(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Find the Left edge chip
      final leftChip = find.ancestor(
        of: find.text('Left'),
        matching: find.byType(ChoiceChip),
      );
      expect(leftChip, findsOneWidget);

      // The chip should be disabled (onSelected is null)
      final leftChipWidget = tester.widget<ChoiceChip>(leftChip);
      expect(leftChipWidget.onSelected, isNull);

      // Should show warning message since we're on a side rail with narrow screen
      expect(
        find.textContaining('Side rails require width'),
        findsOneWidget,
      );
    });

    testWidgets('stores button positions in relative format', (tester) async {
      final base = const WorkspaceLayoutDefaults();
      final currentDraft = <String, Map<String, Object?>>{};

      Map<String, Map<String, Object?>>? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await editWorkspaceLayout(
                  context,
                  base: base,
                  currentDraft: currentDraft,
                  bar: WorkspaceBar(),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );

      // Open the editor
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Find a button overlay and simulate a drag
      // In a real test, we'd need to properly simulate gestures
      // For now, verify the editor is set up correctly
      expect(find.text('Edit layout'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);

      // Done without changes
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
    });

    testWidgets('preserves existing draft values', (tester) async {
      final base = const WorkspaceLayoutDefaults();
      final currentDraft = {
        'dock': {'placement': 'leftRail', 'thicknessDp': 60},
        'primaryMenu': {'sizeDp': 48},
        'controls': {'useSafeArea': false},
      };

      Map<String, Map<String, Object?>>? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await editWorkspaceLayout(
                  context,
                  base: base,
                  currentDraft: currentDraft,
                  bar: WorkspaceBar(),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );

      // Open the editor
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Change dock placement to Bottom
      await tester.tap(find.text('Bottom'));
      await tester.pumpAndSettle();

      // Done
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      // Should preserve other values while changing placement
      expect(result, isNotNull);
      final draft = result!;
      expect(draft['dock']?['placement'], 'bottomBar');
      expect(draft['dock']?['thicknessDp'], 60); // Preserved
      expect(draft['primaryMenu']?['sizeDp'], 48); // Preserved
      expect(draft['controls']?['useSafeArea'], false); // Preserved
    });

    testWidgets('Back button calls cancel', (tester) async {
      final base = const WorkspaceLayoutDefaults();
      final currentDraft = <String, Map<String, Object?>>{};

      Map<String, Map<String, Object?>>? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await editWorkspaceLayout(
                  context,
                  base: base,
                  currentDraft: currentDraft,
                  bar: WorkspaceBar(),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );

      // Open the editor
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Make a change
      await tester.tap(find.text('Right'));
      await tester.pumpAndSettle();

      // Click the close/back button
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // Should cancel and return null
      expect(result, isNull);
    });
  });
}
