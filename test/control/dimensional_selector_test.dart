/// Tests for DimensionalTypeXSelector widget.
library;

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
        TypeXEntry(i: 100030, n: 'S0-integer', a: 1),
        TypeXEntry(i: 100040, n: 'S0-bigint', a: 1),
        TypeXEntry(i: 100342, n: 'S3-bigint', a: 1),
      ];

      mockClient.entries = mockCatalog;
    });

    testWidgets('renders with dimension set', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DimensionalTypeXSelector(
              client: mockClient,
              group: 4,
              onChanged: (_) {},
              dimensionSet: tableTypeDimensionSet,
              dimensionStyle: 'dropdown',
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.byType(DimensionalTypeXSelector), findsOneWidget);
    });

    testWidgets('invokes onChanged with resolved ID', (tester) async {
      int? changedValue;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DimensionalTypeXSelector(
              client: mockClient,
              group: 4,
              onChanged: (value) => changedValue = value,
              dimensionSet: tableTypeDimensionSet,
              dimensionStyle: 'dropdown',
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Find first axis dropdown and select S0
      final firstDropdown = find.byType(DropdownButton<String>).first;
      await tester.tap(firstDropdown);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Private').last);
      await tester.pumpAndSettle();

      // Find second axis dropdown and select integer
      final secondDropdown = find.byType(DropdownButton<String>).last;
      await tester.tap(secondDropdown);
      await tester.pumpAndSettle();

      await tester.tap(find.text('INTEGER').last);
      await tester.pumpAndSettle();

      // Should resolve to 100030
      expect(changedValue, 100030);
    });

    testWidgets('does not invoke stale callback after rebuild', (tester) async {
      var callbackCount = 0;
      int? firstValue;
      int? secondValue;

      // Build with first callback
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DimensionalTypeXSelector(
              client: mockClient,
              group: 4,
              onChanged: (value) {
                callbackCount++;
                firstValue = value;
              },
              dimensionSet: tableTypeDimensionSet,
              dimensionStyle: 'dropdown',
              value: 100030,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Rebuild with different callback
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DimensionalTypeXSelector(
              client: mockClient,
              group: 4,
              onChanged: (value) {
                callbackCount++;
                secondValue = value;
              },
              dimensionSet: tableTypeDimensionSet,
              dimensionStyle: 'dropdown',
              value: 100030,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Make a selection
      final firstDropdown = find.byType(DropdownButton<String>).first;
      await tester.tap(firstDropdown);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Synced-Native-Main').last);
      await tester.pumpAndSettle();

      // Only the second callback should have been invoked
      expect(firstValue, isNull);
      expect(secondValue, 100342);
      expect(callbackCount, 1);
    });

    testWidgets('applies pin values', (tester) async {
      int? changedValue;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DimensionalTypeXSelector(
              client: mockClient,
              group: 4,
              onChanged: (value) => changedValue = value,
              dimensionSet: tableTypeDimensionSet,
              dimensionStyle: 'dropdown',
              pinValues: {'sync': 'S0'},
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // First axis should be pinned and disabled
      final firstDropdown = find.byType(DropdownButton<String>).first;
      final firstDropdownWidget = tester.widget<DropdownButton<String>>(firstDropdown);
      expect(firstDropdownWidget.onChanged, isNull); // Disabled when pinned

      // Second axis should still be enabled
      final secondDropdown = find.byType(DropdownButton<String>).last;
      await tester.tap(secondDropdown);
      await tester.pumpAndSettle();

      await tester.tap(find.text('INTEGER').last);
      await tester.pumpAndSettle();

      // Should resolve to 100030 (S0 + integer)
      expect(changedValue, 100030);
    });

    testWidgets('respects enabled flag', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DimensionalTypeXSelector(
              client: mockClient,
              group: 4,
              onChanged: (_) {},
              dimensionSet: tableTypeDimensionSet,
              dimensionStyle: 'dropdown',
              enabled: false,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // All dropdowns should be disabled
      final dropdowns = tester.widgetList<DropdownButton<String>>(
        find.byType(DropdownButton<String>),
      );

      for (final dropdown in dropdowns) {
        expect(dropdown.onChanged, isNull);
      }
    });

    testWidgets('shows validation error', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Form(
              child: DimensionalTypeXSelector(
                client: mockClient,
                group: 4,
                onChanged: (_) {},
                dimensionSet: tableTypeDimensionSet,
                dimensionStyle: 'dropdown',
                validator: (value) => value == null ? 'Required' : null,
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Trigger validation
      final formState = tester.state<FormState>(find.byType(Form));
      formState.validate();
      await tester.pumpAndSettle();

      expect(find.text('Required'), findsOneWidget);
    });

    testWidgets('initializes from value', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DimensionalTypeXSelector(
              client: mockClient,
              group: 4,
              onChanged: (_) {},
              dimensionSet: tableTypeDimensionSet,
              dimensionStyle: 'dropdown',
              value: 100342,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // First dropdown should show 'Synced-Native-Main'
      expect(find.text('Synced-Native-Main'), findsOneWidget);
      
      // Second dropdown should show 'BIGINT'
      expect(find.text('BIGINT'), findsOneWidget);
    });

    testWidgets('handles keyboard navigation', (tester) async {
      int? changedValue;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DimensionalTypeXSelector(
              client: mockClient,
              group: 4,
              onChanged: (value) => changedValue = value,
              dimensionSet: tableTypeDimensionSet,
              dimensionStyle: 'dropdown',
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Focus on first dropdown
      final firstDropdown = find.byType(DropdownButton<String>).first;
      await tester.tap(firstDropdown);
      await tester.pumpAndSettle();

      // Use keyboard to navigate
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      // Should have selected the first option
      expect(find.text('Private'), findsOneWidget);
    });

    testWidgets('catalog mismatch shows error', (tester) async {
      // Set a value that's not in the active catalog
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DimensionalTypeXSelector(
              client: mockClient,
              group: 4,
              onChanged: (_) {},
              dimensionSet: tableTypeDimensionSet,
              dimensionStyle: 'dropdown',
              value: 999999, // Not in catalog
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Should show catalog mismatch error
      expect(find.textContaining('not in catalog'), findsOneWidget);
    });
  });
}

/// Mock type source for testing
class MockTypeSource implements ITypeSource {
  List<TypeXEntry> entries = [];

  @override
  Future<List<TypeXEntry>> readTypeXCatalog(int tgi, bool dimensional) async {
    return entries;
  }

  @override
  Map<String, jux.DimensionSet> get dimensionSets => {};
}
