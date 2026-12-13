import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mjux/mjux.dart';

class _Domains implements IDomainSource {
  final reads = <bool>[];

  @override
  Future<List<DomainXEntry>> getDomains({bool refresh = false}) async {
    reads.add(refresh);
    return [
      if (refresh)
        const DomainXEntry(id: -1, active: 1, parent: -1, name: 'Channel'),
    ];
  }
}

class _Types implements ITypeSource {
  final reads = <(int, bool)>[];

  @override
  Future<List<TypeXEntry>> getTypeXCatalog({
    required int group,
    bool refresh = false,
  }) async {
    reads.add((group, refresh));
    return [
      TypeXEntry(
        id: 100000,
        key: 0,
        group: group,
        code: 'table',
        name: refresh
            ? 'Private · Custom · INTEGER · Flat, log off'
            : 'Invalid',
        active: 1,
      ),
    ];
  }
}

void main() {
  testWidgets('a domain-only source refreshes an empty channel list', (
    tester,
  ) async {
    final source = _Domains();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DomainSelector(
            client: source,
            value: null,
            mode: DomainSelectorMode.framework,
            label: 'Channel',
            onChanged: (_) => fail('A reload cannot select a channel'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(source.reads, [false, true]);
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    expect(find.text('Channel'), findsWidgets);
    expect(
      tester
          .widget<DropdownButton<int>>(find.byType(DropdownButton<int>))
          .items!
          .single
          .value,
      -1,
    );
  });

  testWidgets(
    'a dimensional field retries an unusable type group without editing the record',
    (tester) async {
      final source = _Types();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DimensionalTypeXSelector(
                client: source,
                group: 4,
                value: 100000,
                onChanged: (_) => fail('A reload cannot overwrite the draft'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No types available'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(source.reads, [(4, false), (4, true)]);
      expect(find.text('Type ID: 100000'), findsOneWidget);
    },
  );
}
