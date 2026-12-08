import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/jcore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mjux/mjux.dart';

void main() {
  group('JsonCFormBinding', () {
    test('edits a mapped row while retaining metadata and other data', () {
      final name = FieldKey();
      final form = FormEditor1(
        title: 'Contact',
        fields: [TextFieldSpec(key: name, label: 'Name')],
      );
      final original = _rows(
        meta: _testMeta(fields: {'id': 3, 'name': 10000}),
        data: [
          [1, 'Alice'],
          [2, 'Bob'],
        ],
      );
      final binding = JsonCFormBinding(
        form: form,
        meta: original.meta,
        data: original.data,
        rowIndex: 1,
        columns: {name: 'name'},
      );

      expect(binding.initialValues, {name: 'Bob'});
      final result = binding.toJsonC(SaveRequested({name: 'Robert'}));
      expect(result.meta, original.meta);
      expect(result.data, [
        [1, 'Alice'],
        [2, 'Robert'],
      ]);
      expect(original.data, [
        [1, 'Alice'],
        [2, 'Bob'],
      ]);
      // Verify grouped format representation
      _verifyGroupedData(
        actual: result.data,
        meta: result.meta,
        expected: '{"data":[[{"id":1,"name":"Alice"},{"id":2,"name":"Robert"}]],"meta":[{}],"result":{"message":"successfull"}}',
      );
    });

    test('validates schema, row, field bindings, and data types', () {
      final name = FieldKey();
      final other = FieldKey();
      final form = FormEditor1(
        title: 'Contact',
        fields: [TextFieldSpec(key: name, label: 'Name')],
      );
      JsonCFormBinding bind(
        _Rows jsonc,
        int row,
        Map<FieldKey, String> columns,
      ) => JsonCFormBinding(
        form: form,
        meta: jsonc.meta,
        data: jsonc.data,
        rowIndex: row,
        columns: columns,
      );
      final valid = _rows(
        meta: _testMeta(fields: {'name': 10000}),
        data: [
          ['Alice'],
        ],
      );

      expect(
        () => bind(
          _rows(
            meta: _testMeta(fields: {'name': 10000}),
            data: [],
          ),
          0,
          {name: 'name'},
        ),
        throwsArgumentError,
      );
      expect(
        () => bind(_rows(meta: _testMeta(fields: {'name': 10000})), 0, {
          name: 'name',
        }),
        throwsArgumentError,
      );
      expect(() => bind(valid, 1, {name: 'name'}), throwsArgumentError);
      expect(() => bind(valid, -1, {name: 'name'}), throwsArgumentError);
      expect(() => bind(valid, 0, {other: 'name'}), throwsArgumentError);
      expect(() => bind(valid, 0, {name: 'missing'}), throwsArgumentError);
      expect(
        () => bind(
          _rows(
            meta: _testMeta(fields: {'name': 999999}),
            data: [
              ['Alice'],
            ],
          ),
          0,
          {name: 'name'},
        ),
        throwsArgumentError,
      );
      expect(
        () => bind(
          _rows(meta: _testMeta(fields: {'name': 10000}), data: [[]]),
          0,
          {name: 'name'},
        ),
        throwsArgumentError,
      );
    });

    test('round trips typed values and preserves null and bounded text', () {
      final text = FieldKey();
      final enabled = FieldKey();
      final count = FieldKey();
      final when = FieldKey();
      final details = FieldKey();
      final fields = [text, enabled, count, when, details];
      final form = FormEditor1(
        title: 'Typed',
        fields: [
          for (final key in fields) TextFieldSpec(key: key, label: 'Value'),
        ],
      );
      final binding = JsonCFormBinding(
        form: form,
        meta: _testMeta(fields: {
          'text': DataTypeRegistry.encodeText(length: 5),
          'enabled': 0,
          'count': 2,
          'when': 4,
          'details': 7,
        }),
        data: [
          [
            null,
            true,
            3,
            1700000000000,
            {'x': 1},
          ],
        ],
        rowIndex: 0,
        columns: {
          text: 'text',
          enabled: 'enabled',
          count: 'count',
          when: 'when',
          details: 'details',
        },
      );
      expect(binding.initialValues[text], isNull);
      expect(binding.initialValues[enabled], 'true');
      expect(binding.initialValues[count], '3');
      expect(binding.initialValues[when], '1700000000000');
      final result = binding.toJsonC(
        SaveRequested({
          text: 'hello',
          enabled: 'false',
          count: '-9',
          when: '1700000000001',
          details: '{"x":2}',
        }),
      );
      expect(result.data, [
        [
          'hello',
          false,
          -9,
          1700000000001,
          {'x': 2},
        ],
      ]);
      expect(
        () => binding.toJsonC(
          SaveRequested({
            text: 'longer',
            enabled: 'false',
            count: '-9',
            when: '1700000000001',
            details: '{"x":2}',
          }),
        ),
        throwsArgumentError,
      );
    });

    test('rejects invalid typed edits without mutating the source', () {
      final enabled = FieldKey();
      final count = FieldKey();
      final details = FieldKey();
      final source = _rows(
        meta: _testMeta(fields: {'enabled': 0, 'count': 2, 'details': 7}),
        data: [
          [
            true,
            1,
            {'ok': true},
          ],
        ],
      );
      final binding = JsonCFormBinding(
        form: FormEditor1(
          title: 'Typed',
          fields: [
            TextFieldSpec(key: enabled, label: 'Enabled'),
            TextFieldSpec(key: count, label: 'Count'),
            TextFieldSpec(key: details, label: 'Details'),
          ],
        ),
        meta: source.meta,
        data: source.data,
        rowIndex: 0,
        columns: {enabled: 'enabled', count: 'count', details: 'details'},
      );
      for (final values in [
        {enabled: 'yes', count: '1', details: '{}'},
        {enabled: 'true', count: 'one', details: '{}'},
        {enabled: 'true', count: '2147483648', details: '{}'},
        {enabled: 'true', count: '1', details: '{'},
      ]) {
        expect(() => binding.toJsonC(SaveRequested(values)), throwsA(anything));
      }
      expect(source.data, [
        [
          true,
          1,
          {'ok': true},
        ],
      ]);
    });

    test('keeps decimal strings exact in JX string mode', () {
      final amount = FieldKey();
      final binding = JsonCFormBinding(
        form: FormEditor1(
          title: 'Amount',
          fields: [TextFieldSpec(key: amount, label: 'Amount')],
        ),
        meta: _testMeta(fields: {'amount': 20000}),
        data: [
          ['12345678901234567890.123456789'],
        ],
        rowIndex: 0,
        columns: {amount: 'amount'},
      );
      expect(binding.initialValues[amount], '12345678901234567890.123456789');
      final result = binding.toJsonC(
        SaveRequested({amount: '999999999999999999.00001'}),
      );
      expect(result.data, [
        [Numeric.fromString('999999999999999999.00001', 5)],
      ]);
      expect(
        () => binding.toJsonC(SaveRequested({amount: 'not a number'})),
        throwsA(anything),
      );
    });

    test('snapshots nested JSON independently and returns immutable data', () {
      final details = FieldKey();
      final sourceDetails = <String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{'value': 'original'},
        ],
      };
      final binding = JsonCFormBinding(
        form: FormEditor1(
          title: 'Details',
          fields: [TextFieldSpec(key: details, label: 'Details')],
        ),
        meta: _testMeta(fields: {'details': 7}),
        data: [
          [sourceDetails],
        ],
        rowIndex: 0,
        columns: {details: 'details'},
      );
      (sourceDetails['items'] as List).clear();
      final saved = binding.toJsonC(SaveRequested(binding.initialValues));
      final object = saved.data[0][0] as Map<String, dynamic>;
      final items = object['items'] as List;
      expect(items, [
        {'value': 'original'},
      ]);
      expect(() => items.clear(), throwsUnsupportedError);
      expect(
        () => (items[0] as Map)['value'] = 'changed',
        throwsUnsupportedError,
      );
    });

    test('handles full signed int64 range in string mode', () {
      final value = FieldKey();
      final binding = JsonCFormBinding(
        form: FormEditor1(
          title: 'ID',
          fields: [TextFieldSpec(key: value, label: 'ID')],
        ),
        meta: _testMeta(fields: {'id': 3}),
        data: [
          ['0'],
        ],
        rowIndex: 0,
        columns: {value: 'id'},
      );
      for (final valid in ['-9223372036854775808', '9223372036854775807']) {
        expect(binding.toJsonC(SaveRequested({value: valid})).data, [
          [BigInt.parse(valid)],
        ]);
      }
      for (final invalid in ['-9223372036854775809', '9223372036854775808']) {
        expect(
          () => binding.toJsonC(SaveRequested({value: invalid})),
          throwsArgumentError,
        );
      }
    });

    test('enforces parameterized numeric precision and scale', () {
      final amount = FieldKey();
      final binding = JsonCFormBinding(
        form: FormEditor1(
          title: 'Amount',
          fields: [TextFieldSpec(key: amount, label: 'Amount')],
        ),
        meta: _testMeta(fields: {
          'amount': DataTypeRegistry.encodeNumeric(precision: 5, scale: 2),
        }),
        data: [
          ['0.00'],
        ],
        rowIndex: 0,
        columns: {amount: 'amount'},
      );
      for (final valid in ['999.99', '-0.01', '00012.30', '1.2300', '1e2']) {
        final decimal = valid == '1e2' ? '100' : valid;
        expect(binding.toJsonC(SaveRequested({amount: valid})).data, [
          [Numeric.fromString(decimal, 2)],
        ]);
      }
      for (final invalid in ['1000.00', '1.234', 'not-a-number']) {
        expect(
          () => binding.toJsonC(SaveRequested({amount: invalid})),
          throwsArgumentError,
        );
      }
    });

    test('edits parsed INT64 values and retains other BigInt cells', () {
      final id = FieldKey();
      final name = FieldKey();
      final meta = _testMeta(fields: {'id': 3, 'name': 10000, 'other': 3});

      // Create test data with BigInt values using grouped format
      final groupedData = '''
      {
        "data": [[
          {"id":9223372036854775807,"name":"Original","other":-9223372036854775808},
          {"id":42,"name":"Other row","other":43}
        ]],
        "meta": [{}],
        "result": {"message":"successfull"}
      }
      ''';

      final data = _groupedToArrays(groupedJson: groupedData, meta: meta);
      // Convert native decoded integers to BigInt for the binding.
      final parsedData = data
          .map(
            (row) => [
              BigInt.parse(row[0].toString()),
              row[1],
              BigInt.parse(row[2].toString()),
            ],
          )
          .toList();

      final source = _rows(meta: meta, data: parsedData);
      expect(source.data[0][0], BigInt.parse('9223372036854775807'));
      final binding = JsonCFormBinding(
        form: FormEditor1(
          title: 'Record',
          fields: [
            TextFieldSpec(key: id, label: 'ID'),
            TextFieldSpec(key: name, label: 'Name'),
          ],
        ),
        meta: source.meta,
        data: source.data,
        rowIndex: 0,
        columns: {id: 'id', name: 'name'},
      );
      expect(binding.initialValues[id], '9223372036854775807');
      final updated = binding.toJsonC(
        SaveRequested({id: '-9223372036854775808', name: 'Edited'}),
      );
      expect(updated.data[0][0], BigInt.parse('-9223372036854775808'));
      expect(updated.data[0][2], BigInt.parse('-9223372036854775808'));
      expect(updated.data[1], [BigInt.from(42), 'Other row', BigInt.from(43)]);
      expect(source.data[0][1], 'Original');

      // Verify grouped format representation
      _verifyGroupedData(
        actual: updated.data,
        meta: updated.meta,
        expected: '''
        {
          "data": [[
            {"id":-9223372036854775808,"name":"Edited","other":-9223372036854775808},
            {"id":42,"name":"Other row","other":43}
          ]],
          "meta": [{}],
          "result": {"message":"successfull"}
        }
        ''',
      );
    });

    test('accepts constructed BigInt cells for INT64 fields', () {
      final id = FieldKey();
      final source = _rows(
        meta: _testMeta(fields: {'id': 3, 'other': 3}),
        data: [
          [BigInt.parse('9223372036854775807'), BigInt.from(7)],
        ],
      );
      final binding = JsonCFormBinding(
        form: FormEditor1(
          title: 'ID',
          fields: [TextFieldSpec(key: id, label: 'ID')],
        ),
        meta: source.meta,
        data: source.data,
        rowIndex: 0,
        columns: {id: 'id'},
      );
      expect(binding.initialValues[id], '9223372036854775807');
      final unchanged = binding.toJsonC(SaveRequested(binding.initialValues));
      expect(unchanged.data, source.data);
      final edited = binding.toJsonC(SaveRequested({id: '8'}));
      // Verify BigInt values in edited result
      expect(edited.data[0][0], BigInt.from(8));
      expect(edited.data[0][1], BigInt.from(7));
    });

    test('normalizes INT64 for display for constructed string cells', () {
      final id = FieldKey();
      final binding = JsonCFormBinding(
        form: FormEditor1(
          title: 'ID',
          fields: [TextFieldSpec(key: id, label: 'ID')],
        ),
        meta: _testMeta(fields: {'id': 3}),
        data: [
          ['00042'],
        ],
        rowIndex: 0,
        columns: {id: 'id'},
      );
      expect(binding.initialValues[id], '42');
      final unchanged = binding.toJsonC(SaveRequested(binding.initialValues));
      expect(unchanged.data, [
        ['00042'],
      ]);
      // Verify normalized BigInt representation
      expect(unchanged.data[0][0], '00042');
    });

    test('retains an unchanged mapped value representation across saves', () {
      final amount = FieldKey();
      final name = FieldKey();
      final binding = JsonCFormBinding(
        form: FormEditor1(
          title: 'Item',
          fields: [
            TextFieldSpec(key: amount, label: 'Amount'),
            TextFieldSpec(key: name, label: 'Name'),
          ],
        ),
        meta: _testMeta(fields: {'amount': 20000, 'name': 10000}),
        data: [
          ['001.2300', 'Original'],
        ],
        rowIndex: 0,
        columns: {amount: 'amount', name: 'name'},
      );
      final first = binding.toJsonC(
        SaveRequested({amount: '001.2300', name: 'First'}),
      );
      final second = binding.toJsonC(
        SaveRequested({amount: '001.2300', name: 'Second'}),
      );
      expect(first.data, [
        ['001.2300', 'First'],
      ]);
      expect(second.data, [
        ['001.2300', 'Second'],
      ]);
    });

    testWidgets('initializes and saves a form through the binding', (
      tester,
    ) async {
      final name = FieldKey();
      final form = FormEditor1(
        title: 'Contact',
        fields: [TextFieldSpec(key: name, label: 'Name')],
      );
      final binding = JsonCFormBinding(
        form: form,
        meta: _testMeta(fields: {'name': 10000}),
        data: [
          ['Alice'],
        ],
        rowIndex: 0,
        columns: {name: 'name'},
      );
      _Rows? saved;
      final surface = const Utility().open(
        form,
        initialValues: binding.initialValues,
        onSave: (request) async {
          saved = binding.toJsonC(request);
          return const SaveSucceeded();
        },
      );
      addTearDown(surface.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SurfaceView(surface: surface)),
        ),
      );
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'Alice',
      );
      await tester.enterText(find.byType(EditableText), 'Bob');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(saved!.data, [
        ['Bob'],
      ]);
    });
  });
}

typedef _Rows = ({
  List<Metadata> meta,
  List<List<dynamic>> data,
});

_Rows _rows({
  List<Metadata> meta = const [],
  List<List<dynamic>> data = const [],
}) => (meta: meta, data: data);

/// Creates test metadata for a simple model with given fields.
List<Metadata> _testMeta({
  required Map<String, int> fields,
  int modelId = 1,
}) {
  final meta = <Metadata>[
    Metadata(
      i: modelId,
      c: 'test_model',
      n: 'Test Model',
      t: 310000, // Single table model
      p: 0,
    ),
  ];

  var fieldId = modelId * 100;
  for (final entry in fields.entries) {
    fieldId++;
    meta.add(
      Metadata(
        i: fieldId,
        c: entry.key,
        n: entry.key,
        t: 400000, // Bidirectional field
        p: modelId,
        dt: entry.value,
      ),
    );
  }

  return meta;
}

/// Converts grouped JSON format to columnar array format for JsonCFormBinding.
List<List<dynamic>> _groupedToArrays({
  required String groupedJson,
  required List<Metadata> meta,
}) {
  final json = jsonDecode(groupedJson) as Map<String, dynamic>;
  final dataJson = json['data'] as List<dynamic>;
  final group = dataJson[0] as List<dynamic>;

  final columnCodes = [for (var i = 1; i < meta.length; i++) meta[i].c];
  final result = <List<dynamic>>[];

  for (final rowJson in group) {
    final rowMap = rowJson as Map<String, dynamic>;
    final rowArray = <dynamic>[];
    for (final code in columnCodes) {
      rowArray.add(rowMap[code]);
    }
    result.add(rowArray);
  }

  return result;
}

/// Converts columnar array format to grouped JSON format for verification.
String _arraysToGrouped({
  required List<List<dynamic>> data,
  required List<Metadata> meta,
}) {
  final columnCodes = [for (var i = 1; i < meta.length; i++) meta[i].c];
  final rows = <String>[];

  for (final rowArray in data) {
    final fields = <String>[];
    for (var i = 0; i < columnCodes.length; i++) {
      final value = rowArray[i];
      final encoded = value is BigInt ? value.toString() : jsonEncode(value);
      fields.add('${jsonEncode(columnCodes[i])}:$encoded');
    }
    rows.add('{${fields.join(',')}}');
  }

  return '{"data":[[${rows.join(',')}]],"meta":[{}],"result":{"message":"successfull"}}';
}

/// Verifies that array data matches expected grouped format.
void _verifyGroupedData({
  required List<List<dynamic>> actual,
  required List<Metadata> meta,
  required String expected,
}) {
  final actualGrouped = _arraysToGrouped(data: actual, meta: meta);
  final actualJson = jsonDecode(actualGrouped);
  final expectedJson = jsonDecode(expected);
  expect(actualJson, expectedJson);
}
