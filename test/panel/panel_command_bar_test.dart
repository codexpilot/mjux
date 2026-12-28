import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/jux.dart' show CommandDef;
import 'package:material_ui/material_ui.dart';
import 'package:mjux/mjux.dart';

void main() {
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
