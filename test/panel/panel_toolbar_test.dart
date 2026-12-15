/// Tests for PanelToolbar component.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/jux.dart' as jux;
import 'package:mjux/src/panel/panel_toolbar.dart';

void main() {
  group('PanelToolbar', () {
    for (final direction in TextDirection.values) {
      testWidgets(
        'Two 44 pt gaps keep Back and Save available in ${direction.name}',
        (tester) async {
          final actions = <String>[];
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(platform: TargetPlatform.iOS),
              home: Scaffold(
                body: Directionality(
                  textDirection: direction,
                  child: PanelToolbar(
                    sections: const [
                      Rect.fromLTWH(0, 0, 44, 50),
                      Rect.fromLTWH(176, 0, 44, 50),
                    ],
                    showBack: true,
                    onBack: () => actions.add('back'),
                    onCommand: actions.add,
                    commands: [
                      jux.CommandDef(command: 'save', label: 'Save'),
                      jux.CommandDef(command: 'refresh', label: 'Refresh'),
                    ],
                    isEnabled: (command) => command != 'refresh',
                  ),
                ),
              ),
            ),
          );
          final back = find.byTooltip('Back');
          final more = find.byTooltip('More commands');
          expect(
            tester.getCenter(back).dx,
            direction == TextDirection.ltr ? 22 : 198,
          );
          expect(
            tester.getCenter(more).dx,
            direction == TextDirection.ltr ? 198 : 22,
          );
          await tester.tap(back);
          await tester.tap(more);
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<PopupMenuItem<String>>(
                  find.widgetWithText(PopupMenuItem<String>, 'Refresh'),
                )
                .enabled,
            isFalse,
          );
          await tester.tap(find.text('Save'));
          await tester.pumpAndSettle();
          expect(actions, ['back', 'save']);
        },
      );
    }

    testWidgets('renders with no commands', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: PanelToolbar(commands: [])),
        ),
      );

      expect(find.byType(PanelToolbar), findsOneWidget);
    });

    testWidgets('has correct height of 50dp', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: PanelToolbar(commands: [])),
        ),
      );

      final container = tester.widget<Container>(find.byType(Container));

      expect(container.constraints?.maxHeight, 50.0);
    });

    testWidgets('shows Back button when showBack is true', (tester) async {
      var backPressed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PanelToolbar(
              commands: const [],
              showBack: true,
              onBack: () => backPressed = true,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.arrow_back), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pump();

      expect(backPressed, true);
    });

    testWidgets('does not show Back button when showBack is false', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: PanelToolbar(commands: [], showBack: false)),
        ),
      );

      expect(find.byIcon(Icons.arrow_back), findsNothing);
    });

    testWidgets('renders command buttons', (tester) async {
      final commands = [
        jux.CommandDef(command: 'refresh', label: 'Refresh'),
        jux.CommandDef(command: 'create', label: 'Create'),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PanelToolbar(commands: commands)),
        ),
      );

      expect(find.text('Refresh'), findsOneWidget);
      expect(find.text('Create'), findsOneWidget);
      expect(find.byType(FilledButton), findsNWidgets(2));
    });

    testWidgets('invokes onCommand callback when button pressed', (
      tester,
    ) async {
      String? pressedCommand;
      final commands = [
        jux.CommandDef(command: 'refresh', label: 'Refresh'),
        jux.CommandDef(command: 'create', label: 'Create'),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PanelToolbar(
              commands: commands,
              onCommand: (cmd) => pressedCommand = cmd,
            ),
          ),
        ),
      );

      await tester.tap(find.text('Refresh'));
      await tester.pump();

      expect(pressedCommand, 'refresh');

      await tester.tap(find.text('Create'));
      await tester.pump();

      expect(pressedCommand, 'create');
    });

    testWidgets('narrow panels keep long commands accessible in the menu', (
      tester,
    ) async {
      String? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 227,
              child: PanelToolbar(
                commands: [
                  jux.CommandDef(
                    command: 'refresh',
                    label: 'Refresh all profiles',
                  ),
                  jux.CommandDef(command: 'create', label: 'Create'),
                ],
                onCommand: (command) => selected = command,
              ),
            ),
          ),
        ),
      );
      expect(find.byType(FilledButton), findsNothing);
      await tester.tap(find.byTooltip('More commands'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Refresh all profiles'));
      await tester.pumpAndSettle();
      expect(selected, 'refresh');
    });

    testWidgets('shows overflow menu when commands exceed max visible', (
      tester,
    ) async {
      final commands = [
        jux.CommandDef(command: 'cmd1', label: 'Command 1'),
        jux.CommandDef(command: 'cmd2', label: 'Command 2'),
        jux.CommandDef(command: 'cmd3', label: 'Command 3'),
        jux.CommandDef(command: 'cmd4', label: 'Command 4'),
        jux.CommandDef(command: 'cmd5', label: 'Command 5'),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PanelToolbar(commands: commands)),
        ),
      );

      // Should show 3 visible buttons + overflow menu button
      expect(find.byType(FilledButton), findsNWidgets(3));
      expect(find.byType(PopupMenuButton<String>), findsOneWidget);

      // First 3 commands should be visible
      expect(find.text('Command 1'), findsOneWidget);
      expect(find.text('Command 2'), findsOneWidget);
      expect(find.text('Command 3'), findsOneWidget);

      // Commands 4 and 5 should be in overflow menu (not visible yet)
      expect(find.text('Command 4'), findsNothing);
      expect(find.text('Command 5'), findsNothing);
    });

    testWidgets('overflow menu shows remaining commands', (tester) async {
      String? pressedCommand;
      final commands = [
        jux.CommandDef(command: 'cmd1', label: 'Command 1'),
        jux.CommandDef(command: 'cmd2', label: 'Command 2'),
        jux.CommandDef(command: 'cmd3', label: 'Command 3'),
        jux.CommandDef(command: 'cmd4', label: 'Command 4'),
        jux.CommandDef(command: 'cmd5', label: 'Command 5'),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PanelToolbar(
              commands: commands,
              onCommand: (cmd) => pressedCommand = cmd,
            ),
          ),
        ),
      );

      // Open overflow menu
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();

      // Now overflow commands should be visible
      expect(find.text('Command 4'), findsOneWidget);
      expect(find.text('Command 5'), findsOneWidget);

      // Tap on overflow command
      await tester.tap(find.text('Command 5'));
      await tester.pumpAndSettle();

      expect(pressedCommand, 'cmd5');
    });

    testWidgets('commands are right-aligned with spacer', (tester) async {
      final commands = [jux.CommandDef(command: 'refresh', label: 'Refresh')];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PanelToolbar(commands: commands)),
        ),
      );

      // Should have a Spacer before commands
      expect(find.byType(Spacer), findsOneWidget);
    });

    testWidgets('Back button appears before commands', (tester) async {
      final commands = [jux.CommandDef(command: 'save', label: 'Save')];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PanelToolbar(
              commands: commands,
              showBack: true,
              onBack: () {},
            ),
          ),
        ),
      );

      // Find Row widget
      final row = tester.widget<Row>(
        find.descendant(
          of: find.byType(PanelToolbar),
          matching: find.byType(Row),
        ),
      );

      // Verify order: Back button (IconButton) comes before Spacer comes before commands (FilledButton)
      final children = row.children;
      var iconButtonIndex = -1;
      var spacerIndex = -1;
      var filledButtonIndex = -1;

      for (var i = 0; i < children.length; i++) {
        if (children[i] is IconButton) iconButtonIndex = i;
        if (children[i] is Spacer) spacerIndex = i;
        if (children[i] is FilledButton) filledButtonIndex = i;
      }

      expect(iconButtonIndex >= 0, true);
      expect(spacerIndex >= 0, true);
      expect(filledButtonIndex >= 0, true);
      expect(iconButtonIndex < spacerIndex, true);
      expect(spacerIndex < filledButtonIndex, true);
    });
  });
}
