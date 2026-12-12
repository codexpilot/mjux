/// Tests for PanelTopBar component.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mjux/src/jux/panelx/panel_top_bar.dart';

void main() {
  group('PanelTopBar', () {
    testWidgets('renders title correctly', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PanelTopBar(
              title: 'Test Panel',
            ),
          ),
        ),
      );

      expect(find.text('Test Panel'), findsOneWidget);
    });

    testWidgets('has correct height of 60dp', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PanelTopBar(
              title: 'Test Panel',
            ),
          ),
        ),
      );

      final container = tester.widget<Container>(
        find.ancestor(
          of: find.text('Test Panel'),
          matching: find.byType(Container),
        ).first,
      );

      expect(container.constraints?.maxHeight, 60.0);
    });

    testWidgets('applies corner offsets to Row padding', (tester) async {
      const testOffsets = EdgeInsets.only(left: 64.0, right: 64.0);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PanelTopBar(
              title: 'Test Panel',
              cornerOffsets: testOffsets,
            ),
          ),
        ),
      );

      // Find the Padding that is a direct ancestor of the Row containing the title
      final padding = tester.widget<Padding>(
        find.ancestor(
          of: find.text('Test Panel'),
          matching: find.byType(Padding),
        ).first,
      );

      expect(padding.padding, testOffsets);
    });

    testWidgets('shows alert badge when provided', (tester) async {
      const testBadge = Icon(Icons.warning, key: Key('alert_badge'));

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PanelTopBar(
              title: 'Test Panel',
              alertBadge: testBadge,
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('alert_badge')), findsOneWidget);
    });

    testWidgets('does not show alert badge when not provided', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PanelTopBar(
              title: 'Test Panel',
            ),
          ),
        ),
      );

      expect(find.byType(Icon), findsNothing);
    });

    testWidgets('shows Close button when trailingAction is close', (tester) async {
      var closePressed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PanelTopBar(
              title: 'Test Panel',
              trailingAction: PanelTopBarAction.close,
              onTrailingAction: () => closePressed = true,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.close), findsOneWidget);
      expect(find.widgetWithIcon(IconButton, Icons.close), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();

      expect(closePressed, true);
    });

    testWidgets('shows Change mode button when trailingAction is changeMode', (tester) async {
      var changeModePressed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PanelTopBar(
              title: 'Test Panel',
              trailingAction: PanelTopBarAction.changeMode,
              onTrailingAction: () => changeModePressed = true,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
      expect(find.widgetWithIcon(IconButton, Icons.edit_outlined), findsOneWidget);

      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pump();

      expect(changeModePressed, true);
    });

    testWidgets('does not show trailing button when trailingAction is null', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PanelTopBar(
              title: 'Test Panel',
            ),
          ),
        ),
      );

      expect(find.byType(IconButton), findsNothing);
    });

    testWidgets('title has ellipsis overflow', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              child: PanelTopBar(
                title: 'Very Long Panel Title That Should Overflow',
              ),
            ),
          ),
        ),
      );

      final text = tester.widget<Text>(find.text('Very Long Panel Title That Should Overflow'));
      expect(text.overflow, TextOverflow.ellipsis);
      expect(text.maxLines, 1);
    });
  });
}
