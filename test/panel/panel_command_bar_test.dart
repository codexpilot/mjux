import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/jux.dart' show CommandDef, MessagePack;
import 'package:material_ui/material_ui.dart';
import 'package:mjux/mjux.dart';

void main() {
  testWidgets(
    'compact RTL commands keep pinned edges, spoken names and tooltips',
    (tester) async {
      final calls = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: JuxLocalizationScope(
            appKey: 'studio',
            runtimePacks: [
              MessagePack(
                locale: 'en',
                messages: const {
                  'command.save': 'Save',
                  'command.save.accessibleName': 'Save current table',
                  'command.save.tooltip': 'Apply changes',
                },
              ),
            ],
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: SizedBox(
                  width: 160,
                  child: PanelCommandBar(
                    panelKey: 'form',
                    commands: const [
                      CommandDef(command: 'cancel', label: 'Cancel'),
                      CommandDef(command: 'save', label: 'Save'),
                      CommandDef(command: 'related', label: 'Related'),
                      CommandDef(command: 'copy', label: 'Copy'),
                      CommandDef(command: 'add', label: 'Add'),
                    ],
                    isEnabled: (code) => code != 'save',
                    onCommand: calls.add,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      Finder control(String name) => find.byKey(ValueKey('form-$name'));
      final cancel = tester.getRect(control('cancel'));
      final save = tester.getRect(control('save'));
      expect(cancel.right - save.left, 160);
      expect(save.size, const Size.square(48));
      expect(find.byTooltip('Apply changes'), findsOneWidget);
      expect(find.bySemanticsLabel('Save current table'), findsOneWidget);
      await tester.drag(control('action-scroll'), const Offset(180, 0));
      await tester.pumpAndSettle();
      expect(tester.getRect(control('cancel')), cancel);
      expect(tester.getRect(control('save')), save);
      await tester.tap(control('save'));
      await tester.tap(control('add'));
      expect(calls, ['add']);
    },
  );

  testWidgets(
    'scrollable Save follows the current permission and saving state',
    (tester) async {
      final calls = <String>[];
      var saving = false;
      var permitted = true;
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return SizedBox(
                  width: 75,
                  child: PanelCommandBar(
                    panelKey: 'form',
                    commands: [
                      if (permitted)
                        const CommandDef(command: 'save', label: 'Save'),
                      const CommandDef(command: 'cancel', label: 'Cancel'),
                    ],
                    isEnabled: (code) => code != 'save' || !saving,
                    onCommand: calls.add,
                  ),
                );
              },
            ),
          ),
        ),
      );

      final save = find.byKey(const ValueKey('form-save'));
      final scroll = find.byKey(const ValueKey('form-action-scroll'));
      expect(scroll, findsOneWidget);
      await tester.drag(scroll, const Offset(-80, 0));
      await tester.pumpAndSettle();
      expect(save.hitTestable(), findsOneWidget);
      update(() => saving = true);
      await tester.pump();
      expect(tester.widget<IconButton>(save).onPressed, isNull);
      await tester.tap(save);
      expect(calls, isEmpty);
      update(() => permitted = false);
      await tester.pumpAndSettle();
      expect(save, findsNothing);
      expect(scroll, findsNothing);
      update(() {
        saving = false;
        permitted = true;
      });
      await tester.pumpAndSettle();
      await tester.drag(scroll, const Offset(-80, 0));
      await tester.pumpAndSettle();
      await tester.tap(save);
      expect(calls, ['save']);
    },
  );
}
