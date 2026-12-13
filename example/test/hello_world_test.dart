import 'package:flutter_test/flutter_test.dart';
import 'package:mjux/mjux.dart';
import 'package:mjux_example/main.dart' as example;

void main() {
  testWidgets('shows Hello World inside the MJUX panel', (tester) async {
    example.main();
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(PanelScaffold),
        matching: find.text('Hello, World!'),
      ),
      findsOneWidget,
    );
  });
}
