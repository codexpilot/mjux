import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mjux/mjux.dart';

void main() {
  Widget wrap(AuxiliarySourceView view) => MaterialApp(
    home: Scaffold(body: SingleChildScrollView(child: view)),
  );

  testWidgets('displays only loading state, not stale labels', (tester) async {
    await tester.pumpWidget(
      wrap(
        const AuxiliarySourceView(
          title: 'Related tables',
          status: AuxiliarySourceStatus.loading,
          labels: ['stale'],
        ),
      ),
    );
    expect(find.text('Related tables'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('stale'), findsNothing);
  });

  testWidgets('displays empty and truncated results', (tester) async {
    await tester.pumpWidget(
      wrap(
        const AuxiliarySourceView(
          title: 'Related tables',
          status: AuxiliarySourceStatus.loaded,
          mayBeTruncated: true,
        ),
      ),
    );
    expect(find.text('No related records'), findsOneWidget);
    expect(find.text('Results may be incomplete.'), findsOneWidget);
  });

  testWidgets('displays loaded labels and incomplete warning', (tester) async {
    await tester.pumpWidget(
      wrap(
        const AuxiliarySourceView(
          title: 'Related tables',
          status: AuxiliarySourceStatus.loaded,
          labels: ['Customers', 'Products'],
          mayBeTruncated: true,
        ),
      ),
    );
    expect(find.text('Customers'), findsOneWidget);
    expect(find.text('Products'), findsOneWidget);
    expect(find.text('Results may be incomplete.'), findsOneWidget);
  });

  testWidgets('hides stale labels on failure and invokes retry', (
    tester,
  ) async {
    var retries = 0;
    await tester.pumpWidget(
      wrap(
        AuxiliarySourceView(
          title: 'Related tables',
          status: AuxiliarySourceStatus.failed,
          labels: const ['stale'],
          onRetry: () => retries++,
        ),
      ),
    );
    expect(find.text('Could not load related records.'), findsOneWidget);
    expect(find.text('stale'), findsNothing);
    await tester.tap(find.text('Retry'));
    expect(retries, 1);
  });
}
