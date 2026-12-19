/// Tests for DimensionalTypeXSelector widget.
library;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/jux.dart' as jux;
import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mjux/src/control/dimensional_selector.dart';

void main() {
  group('DimensionalTypeXSelector', () {
    late MockTypeSource mockClient;
    late jux.DimensionSet tableTypeDimensionSet;
    late List<TypeXEntry> mockCatalog;

    setUp(() {
      mockClient = MockTypeSource();

      // Create a simplified tableType dimension set for testing
      tableTypeDimensionSet = jux.DimensionSet(
        typexGroup: 4,
        axes: [
          jux.DimensionAxis(
            key: 'sync',
            label: 'Sync scope',
            options: [
              jux.DimensionOption(key: 'S0', label: 'Private'),
              jux.DimensionOption(key: 'S3', label: 'Synced-Native-Main'),
            ],
          ),
          jux.DimensionAxis(
            key: 'format',
            label: 'ID type',
            options: [
              jux.DimensionOption(key: 'integer', label: 'INTEGER'),
              jux.DimensionOption(key: 'bigint', label: 'BIGINT'),
            ],
          ),
        ],
        rows: [
          jux.DimensionRow(
            i: 100030,
            values: {'sync': 'S0', 'format': 'integer'},
          ),
          jux.DimensionRow(
            i: 100040,
            values: {'sync': 'S0', 'format': 'bigint'},
          ),
          jux.DimensionRow(
            i: 100342,
            values: {'sync': 'S3', 'format': 'bigint'},
          ),
        ],
      );

      mockCatalog = [
        for (final row in tableTypeDimensionSet.rows)
          TypeXEntry(
            id: row.i,
            key: row.i,
            name: 'Type ${row.i}',
            code: 'type_${row.i}',
            group: 4,
            active: 1,
          ),
      ];
      mockClient.entries = mockCatalog;
    });

    final apply = find.byKey(const ValueKey('applyType'));
    final changes = <int?>[];
    setUp(changes.clear);
    Future<void> render(
      WidgetTester tester, {
      String style = 'dropdown',
      int? value,
      Map<String, String>? pins,
      bool enabled = true,
      bool Function()? canApply,
      bool comboOverride = false,
      double width = 440,
    }) async {
      final first = tableTypeDimensionSet.axes.first;
      final set = comboOverride
          ? jux.DimensionSet(
              typexGroup: 4,
              axes: [
                jux.DimensionAxis(
                  key: first.key,
                  label: first.label,
                  options: first.options,
                  style: 'combo',
                ),
                tableTypeDimensionSet.axes.last,
              ],
              rows: tableTypeDimensionSet.rows,
            )
          : tableTypeDimensionSet;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(
                width: width,
                child: Form(
                  child: DimensionalTypeXSelector(
                    client: mockClient,
                    group: 4,
                    value: value,
                    enabled: enabled,
                    dimensionSet: set,
                    dimensionStyle: style,
                    pinValues: pins,
                    onChanged: changes.add,
                    canApply: canApply,
                    validator: (id) => id == null ? 'Required' : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    testWidgets('dropdown waits for confirmation, then emits the ID once', (
      tester,
    ) async {
      await render(tester);
      final dropdown = find.byType(DropdownButtonFormField<String>);
      expect(dropdown, findsOneWidget);
      await tap(tester, dropdown);
      await tap(tester, find.text('Private').last);
      await tap(tester, dropdown.last);
      await tap(tester, find.text('INTEGER').last);
      expect(changes, isEmpty);
      await tap(tester, apply);
      await tap(tester, apply);
      expect(changes, [100030]);
    });

    testWidgets('cancel and stale callbacks cannot apply a pending choice', (
      tester,
    ) async {
      var current = true;
      await render(
        tester,
        style: 'buttons',
        value: 100030,
        canApply: () => current,
      );
      final remote = find.text('Synced-Native-Main');
      await tap(tester, remote);
      expect(find.text('BIGINT'), findsOneWidget);
      final stale = tester.widget<FilledButton>(apply).onPressed!;
      await tap(tester, find.text('Cancel selection'));
      stale();
      expect(find.text('Type 100030 (100030)'), findsOneWidget);
      await tap(tester, remote);
      current = false;
      await tap(tester, apply);
      expect(changes, isEmpty);
    });

    testWidgets('pin is locked, remaining dropdown resolves within the pin', (
      tester,
    ) async {
      await render(tester, pins: {'sync': 'S0'});
      expect(find.byIcon(Icons.link), findsOneWidget);
      expect(find.text('Private'), findsOneWidget);
      await tap(tester, find.byType(DropdownButtonFormField<String>));
      await tap(tester, find.text('INTEGER').last);
      expect(changes, isEmpty);
      await tap(tester, apply);
      expect(changes, [100030]);
    });

    testWidgets('disabled fields cannot emit', (tester) async {
      await render(tester, value: 100030, enabled: false);
      final dropdowns = tester.widgetList<DropdownButton<String>>(
        find.byType(DropdownButton<String>),
      );
      expect(dropdowns, isNotEmpty);
      for (final dropdown in dropdowns) {
        expect(dropdown.onChanged, isNull);
      }
      expect(apply, findsNothing);
      expect(changes, isEmpty);
    });

    testWidgets('validation uses the confirmed value', (tester) async {
      await render(tester);
      expect(tester.state<FormState>(find.byType(Form)).validate(), isFalse);
      await tester.pumpAndSettle();
      expect(find.text('Required'), findsOneWidget);
    });

    testWidgets('initializes the saved value with a locked axis', (
      tester,
    ) async {
      await render(tester, value: 100342);
      expect(find.text('Synced-Native-Main'), findsOneWidget);
      expect(find.text('BIGINT'), findsOneWidget);
      expect(find.byIcon(Icons.lock), findsOneWidget);
      expect(tester.widget<FilledButton>(apply).onPressed, isNull);
    });

    testWidgets(
      'axis combo overrides dropdown, rejects free text and accepts Enter',
      (tester) async {
        await render(tester, comboOverride: true);
        final input = find.byType(TextField);
        await tester.enterText(input, 'unmatched');
        await tester.pumpAndSettle();
        expect(tester.widget<FilledButton>(apply).onPressed, isNull);
        await tester.enterText(input, 'Synced');
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(changes, isEmpty);
        await tap(tester, apply);
        expect(changes, [100342]);
      },
    );

    testWidgets('buttons scroll within the axis without shrinking the labels', (
      tester,
    ) async {
      await render(tester, style: 'buttons', width: 190);
      final row = find.byKey(const ValueKey(('axis', 'sync')));
      final scroll = find.descendant(
        of: row,
        matching: find.byType(Scrollable),
      );
      final offset = tester.state<ScrollableState>(scroll).position;
      await tester.drag(scroll, const Offset(-180, 0));
      await tester.pumpAndSettle();
      expect(offset.pixels, greaterThan(0));
      await tap(tester, find.text('Synced-Native-Main'));
      await tap(tester, apply);
      expect(changes, [100342]);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'unavailable saved ID remains visible for explicit replacement',
      (tester) async {
        await render(tester, value: 999999);
        expect(find.textContaining('999999 is unavailable'), findsOneWidget);
        expect(changes, isEmpty);
      },
    );

    testWidgets('missing active coordinates block confirmation', (
      tester,
    ) async {
      mockCatalog.add(
        const TypeXEntry(
          id: 999999,
          key: 1,
          name: 'New',
          code: 'new',
          group: 4,
          active: 1,
        ),
      );
      await render(tester, value: 100030);
      expect(find.textContaining('definitions disagree'), findsOneWidget);
      expect(apply, findsNothing);
    });
  });
}

class MockTypeSource implements ITypeSource {
  List<TypeXEntry> entries = [];
  @override
  Future<List<TypeXEntry>> getTypeXCatalog({
    required int group,
    bool refresh = false,
  }) async => entries;
}
