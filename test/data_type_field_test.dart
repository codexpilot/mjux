import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mjux/src/control/data_type_field.dart';

void main() {
  testWidgets(
    'full DataTypeX catalog builds only visible rows and returns the exact ID',
    (tester) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final choices = <Object, String>{
        for (var i = 10000; i < 25060; i++) BigInt.from(i): 'Type $i',
      };
      Object? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DataTypeField(
              choices: choices,
              value: BigInt.from(10000),
              focusNode: focus,
              decoration: const InputDecoration(labelText: 'Data type'),
              onChanged: (id) => selected = id,
            ),
          ),
        ),
      );
      expect(find.text('Type 10000'), findsOneWidget);
      expect(find.byType(ListTile, skipOffstage: false), findsNothing);
      await tester.tap(find.text('Type 10000'));
      await tester.pumpAndSettle();
      expect(find.byType(ListTile).evaluate().length, inInclusiveRange(1, 32));
      expect(find.text('Type 25059'), findsNothing);
      await tester.enterText(find.byType(TextField), 'missing');
      await tester.pumpAndSettle();
      expect(find.byType(ListTile), findsNothing);
      await tester.enterText(find.byType(TextField), '25059');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Type 25059'));
      await tester.pumpAndSettle();
      expect(selected, BigInt.from(25059));
      expect(find.byType(AlertDialog), findsNothing);
      await tester.tap(find.text('Type 10000'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(selected, BigInt.from(25059));
    },
  );
}
