import 'dart:convert';

import 'package:jcore/jcore.dart';

import '../catalog/form_editor_1.dart';

// Re-export Metadata for form binding API
export 'package:jcore/jcore.dart' show Metadata;

// DataTypeX wire IDs for the scalar types handled by forms.
const _booleanType = 0;
const _smallintType = 1;
const _int32Type = 2;
const _int64Type = 3;
const _datetimeType = 4;
const _timeType = 5;
const _uuidType = 6;
const _jsonbType = 7;

/// Binds form fields to one row of JX tabular data using JCore's type catalog.
///
/// The binding snapshots its input. Use [initialValues] when opening a surface,
/// then pass its save request to [toJsonC]. Unbound columns and other rows are
/// preserved. Field types are extracted from metadata descriptors. Edited
/// decimals become [Numeric] values when the encoding uses numeric strings.
/// Values are displayed as text; datetime and time use JCore's integer
/// representations, not localized dates or times.
final class JsonCFormBinding {
  factory JsonCFormBinding({
    required FormEditor1 form,
    required List<Metadata> meta,
    required List<List<dynamic>> data,
    required int rowIndex,
    required Map<FieldKey, String> columns,
  }) {
    final metaErrors = <String>[];
    if (meta.isEmpty) {
      metaErrors.add('Metadata cannot be empty');
    } else {
      if (!meta[0].isModelX) {
        metaErrors.add('meta[0] must be a ModelX descriptor');
      }
      for (var i = 1; i < meta.length; i++) {
        if (!meta[i].isFieldX) {
          metaErrors.add('meta[$i] must be a FieldX descriptor');
        }
        final dt = meta[i].dt;
        if (dt == null || !DataTypeRegistry.isValid(dt)) {
          metaErrors.add('Invalid data type for field ${meta[i].c}: $dt');
        }
      }
    }
    if (metaErrors.isNotEmpty) throw ArgumentError(metaErrors.join('; '));

    final fieldCount = meta.length - 1; // Exclude ModelX descriptor
    if (data.any((row) => row.length != fieldCount)) {
      throw ArgumentError('Every data row must have $fieldCount columns.');
    }
    if (rowIndex < 0 || rowIndex >= data.length) {
      throw ArgumentError.value(rowIndex, 'rowIndex', 'Row does not exist.');
    }

    final fieldKeys = form.fields.map((field) => field.key).toSet();
    final fieldCodes = {for (var i = 1; i < meta.length; i++) meta[i].c};
    if (columns.length != fieldKeys.length ||
        columns.keys.any((key) => !fieldKeys.contains(key)) ||
        columns.values.toSet().length != columns.length ||
        columns.values.any((code) => !fieldCodes.contains(code))) {
      throw ArgumentError(
        'Each form field must map to a unique metadata field.',
      );
    }

    final frozenMeta = List<Metadata>.unmodifiable(meta);
    final types = [for (var i = 1; i < frozenMeta.length; i++) frozenMeta[i].dt!];
    final frozenData = List<List<dynamic>>.unmodifiable(
      data.map((row) => _freezeRow(row, types)),
    );

    final row = frozenData[rowIndex];
    final initial = <FieldKey, String?>{};
    for (final field in form.fields) {
      final fieldCode = columns[field.key]!;
      final columnIndex = _findColumnIndex(frozenMeta, fieldCode);
      if (columnIndex < 0) {
        throw ArgumentError('Field $fieldCode not found in metadata');
      }
      final display = _displayValue(
        row[columnIndex],
        frozenMeta[columnIndex + 1].dt!,
      );
      _validateChoice(field, display);
      initial[field.key] = display;
    }

    return JsonCFormBinding._(
      form,
      frozenMeta,
      frozenData,
      rowIndex,
      Map.unmodifiable(columns),
      Map.unmodifiable(initial),
    );
  }

  JsonCFormBinding._(
    this._form,
    this._meta,
    this._data,
    this._rowIndex,
    this._columns,
    this.initialValues,
  );

  final FormEditor1 _form;
  final List<Metadata> _meta;
  final List<List<dynamic>> _data;
  final int _rowIndex;
  final Map<FieldKey, String> _columns;

  /// Values keyed by the same [FieldKey] objects used in the form.
  final Map<FieldKey, String?> initialValues;

  /// Returns a new immutable data snapshot containing the submitted row.
  ///
  /// The original cell is retained when its displayed value is unchanged.
  /// Invalid or unrepresentable edited values throw [ArgumentError].
  ///
  /// The returned structure has the same metadata,
  /// with the edited row updated and all other rows unchanged.
  ({
    List<Metadata> meta,
    List<List<dynamic>> data,
  })
  toJsonC(SaveRequested request) {
    if (request.values.length != _columns.length ||
        request.values.keys.any((key) => !_columns.containsKey(key))) {
      throw ArgumentError('Save values must contain exactly the bound fields.');
    }

    final row = List<dynamic>.of(_data[_rowIndex]);

    for (final field in _form.fields) {
      final value = request.values[field.key];
      _validateChoice(field, value);
      if (value == initialValues[field.key]) continue;
      final fieldCode = _columns[field.key]!;
      final columnIndex = _findColumnIndex(_meta, fieldCode);
      if (columnIndex < 0) {
        throw ArgumentError('Field $fieldCode not found in metadata');
      }
      row[columnIndex] = _parseValue(
        value,
        _meta[columnIndex + 1].dt!,
      );
    }

    return (
      meta: _meta,
      data: List<List<dynamic>>.unmodifiable([
        ..._data.take(_rowIndex),
        List<dynamic>.unmodifiable(row),
        ..._data.skip(_rowIndex + 1),
      ]),
    );
  }

  /// Find the column index for a field code in metadata (0-based in data array).
  static int _findColumnIndex(List<Metadata> meta, String code) {
    for (var i = 1; i < meta.length; i++) {
      if (meta[i].c == code) return i - 1;
    }
    return -1;
  }
}

void _validateChoice(FieldSpec field, String? value) {
  if (field is ChoiceFieldSpec &&
      value != null &&
      !field.options.contains(value)) {
    throw ArgumentError('Invalid choice for ${field.label}.');
  }
}

String? _displayValue(dynamic value, int type) {
  if (value == null) return null;
  if (_isTextType(type)) {
    if (value is! String) {
      throw ArgumentError('Expected a string for type $type.');
    }
    _checkTextLength(value, type);
    return value;
  }
  if (type == _booleanType) {
    if (value is! bool) throw ArgumentError('Expected a boolean.');
    return value.toString();
  }
  if (_isInteger(type)) {
    // INT64 always uses string mode in grouped JSON format
    final stringMode = type == _int64Type;
    if (stringMode ? value is! BigInt && value is! String : value is! int) {
      throw ArgumentError('Unexpected integer representation for type $type.');
    }
    final text = value.toString();
    return _parseInteger(text, type, stringMode).toString();
  }
  if (DataTypeRegistry.isValidNumeric(type)) {
    // NUMERIC always uses string mode in grouped JSON format
    if (value is! String && value is! Numeric) {
      throw ArgumentError('Unexpected numeric representation.');
    }
    final text = value.toString();
    _checkDecimal(value as Object, type);
    if (value is num && !value.isFinite) {
      throw ArgumentError('Non-finite numeric value.');
    }
    return text;
  }
  if (type == _jsonbType) return jsonEncode(value);
  throw ArgumentError('Unsupported jcore data type $type.');
}

dynamic _parseValue(String? value, int type) {
  if (value == null) return null;
  if (_isTextType(type)) {
    _checkTextLength(value, type);
    return value;
  }
  if (type == _booleanType) {
    if (value == 'true') return true;
    if (value == 'false') return false;
    throw ArgumentError('Boolean must be true or false.');
  }
  if (_isInteger(type)) {
    // INT64 always uses string mode in grouped JSON format
    final stringMode = type == _int64Type;
    final integer = _parseInteger(value, type, stringMode);
    return stringMode ? integer : integer.toInt();
  }
  if (DataTypeRegistry.isValidNumeric(type)) {
    _checkDecimal(value, type);
    // NUMERIC always uses string mode in grouped JSON format
    final decoded = DataTypeRegistry.decodeNumeric(type)!;
    final decimal = _expandDecimal(value);
    final scale = decoded.scale ?? _decimalScale(decimal);
    try {
      return Numeric.fromString(decimal, scale);
    } on FormatException catch (error) {
      throw ArgumentError('Invalid exact decimal: ${error.message}');
    }
  }
  if (type == _jsonbType) {
    try {
      return _freezeJson(jsonDecode(value));
    } on FormatException catch (error) {
      throw ArgumentError('Invalid JSON: ${error.message}');
    }
  }
  throw ArgumentError('Unsupported jcore data type $type.');
}

bool _isInteger(int type) =>
    type == _smallintType ||
    type == _int32Type ||
    type == _int64Type ||
    type == _datetimeType ||
    type == _timeType;

BigInt _parseInteger(String value, int type, bool stringMode) {
  if (!RegExp(r'^[+-]?\d+$').hasMatch(value)) {
    throw ArgumentError('Expected an integer.');
  }
  final parsed = BigInt.parse(value);
  final bits = type == _smallintType
      ? 16
      : type == _int32Type
      ? 32
      : 64;
  final limit = BigInt.one << (bits - 1);
  final min = -limit;
  final max = limit - BigInt.one;
  if (parsed < min || parsed > max) {
    throw ArgumentError('Integer is out of range.');
  }
  if (!stringMode &&
      const bool.fromEnvironment('dart.library.js_interop') &&
      parsed.abs() > BigInt.from(9007199254740991)) {
    throw ArgumentError('Raw integer exceeds the exact portable range.');
  }
  return parsed;
}

void _checkTextLength(String value, int type) {
  final limit = DataTypeRegistry.decodeText(type);
  if (limit != null && value.length > limit) {
    throw ArgumentError('Text exceeds length $limit.');
  }
}

void _checkDecimal(Object value, int type) {
  final decoded = DataTypeRegistry.decodeNumeric(type);
  if (decoded == null) {
    throw ArgumentError('Not a numeric type: $type');
  }
  final error = numericValueError(
    value,
    precision: decoded.precision,
    scale: decoded.scale,
  );
  if (error != null) throw ArgumentError(error);
}

bool _isTextType(int type) =>
    DataTypeRegistry.isValidText(type) || type == _uuidType;

int _decimalScale(String value) {
  final point = value.indexOf('.');
  return point < 0 ? 0 : value.length - point - 1;
}

String _expandDecimal(String value) {
  final input = value.trim();
  final match = RegExp(r'^([+-]?)(\d*)(?:\.(\d*))?(?:[eE]([+-]?\d+))?$')
      .firstMatch(input);
  if (match == null) throw ArgumentError('Expected an exact decimal value.');

  final whole = match.group(2)!;
  final fraction = match.group(3) ?? '';
  final digits = '$whole$fraction';
  if (digits.isEmpty) throw ArgumentError('Expected an exact decimal value.');

  final exponentText = match.group(4);
  final exponent = exponentText == null ? 0 : int.tryParse(exponentText);
  if (exponent == null || exponent.abs() > 10000) {
    throw ArgumentError('Decimal exponent is out of range.');
  }

  final decimalPosition = whole.length + exponent;
  final String expanded;
  if (decimalPosition <= 0) {
    expanded = '0.${'0' * -decimalPosition}$digits';
  } else if (decimalPosition >= digits.length) {
    expanded = '$digits${'0' * (decimalPosition - digits.length)}';
  } else {
    expanded =
        '${digits.substring(0, decimalPosition)}.'
        '${digits.substring(decimalPosition)}';
  }
  return '${match.group(1)}$expanded';
}

List<dynamic> _freezeRow(List<dynamic> row, List<int> types) {
  return List<dynamic>.unmodifiable([
    for (var i = 0; i < row.length; i++)
      if (row[i] is BigInt && types[i] == _int64Type)
        row[i]
      else
        _freezeJson(row[i]),
  ]);
}

dynamic _freezeJson(dynamic value) {
  if (value == null ||
      value is String ||
      value is bool ||
      value is int ||
      value is Numeric) {
    return value;
  }
  if (value is double && value.isFinite) return value;
  if (value is List) return List<dynamic>.unmodifiable(value.map(_freezeJson));
  if (value is Map) {
    final result = <String, dynamic>{};
    for (final entry in value.entries) {
      if (entry.key is! String) {
        throw ArgumentError('JSON object keys must be strings.');
      }
      result[entry.key as String] = _freezeJson(entry.value);
    }
    return Map<String, dynamic>.unmodifiable(result);
  }
  throw ArgumentError('Value is not JSON encodable.');
}
