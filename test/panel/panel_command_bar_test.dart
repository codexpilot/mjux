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
                  child: PanelCommandBar.fromCommands(
                    panelKey: 'form',
                    config: const PanelActionBarConfig(),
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

  testWidgets('overflow rechecks Save when its availability changes', (
    tester,
  ) async {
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
                child: PanelCommandBar.fromCommands(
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

    Future<void> chooseSave(VoidCallback change) async {
      await tester.tap(find.byKey(const ValueKey('form-more')));
      await tester.pumpAndSettle();
      update(change);
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
    }

    await chooseSave(() => saving = true);
    expect(calls, isEmpty);
    update(() => saving = false);
    await tester.pump();
    await chooseSave(() => permitted = false);
    expect(calls, isEmpty);
    update(() => permitted = true);
    await tester.pump();
    await chooseSave(() {});
    expect(calls, ['save']);
  });
}
