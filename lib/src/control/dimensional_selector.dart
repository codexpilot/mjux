import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';

import 'type_catalog_builder.dart';

/// A dimensional selector for table types (TypeX group 4).
///
/// Instead of showing 86+ types in a flat dropdown, this widget presents
/// 4 cascading dimension selectors that calculate the matching type ID:
/// 1. Scope (Private/Main)
/// 2. ID Generation Algorithm (Custom/Auto-inc/Epoch-SS)
/// 3. ID Data Type (INTEGER/BIGINT/UUID)
/// 4. Table Structure (Flat log off, Flat log on, etc.)
///
/// When all 4 dimensions are selected, the widget finds the matching TypeX
/// entry and returns its ID via onChanged callback.
class DimensionalTypeXSelector extends StatelessWidget {
  const DimensionalTypeXSelector({
    super.key,
    required this.client,
    required this.group,
    required this.onChanged,
    this.value,
    this.label,
    this.enabled = true,
    this.validator,
  });

  final ITypeSource client;

  /// The currently selected TypeX ID.
  final int? value;

  /// The TypeX group to fetch (should be 4 for table types).
  final int group;

  /// Callback invoked when a valid type combination is selected.
  final ValueChanged<int?> onChanged;

  /// Optional label for the form field group.
  final String? label;

  /// Whether the selectors are enabled (default: true).
  final bool enabled;

  /// Optional validator for form validation.
  final String? Function(int?)? validator;

  @override
  Widget build(BuildContext context) => TypeCatalogBuilder(
    source: client,
    group: group,
    label: label,
    dimensional: true,
    builder: (entries) =>
        _Dimensions(key: ObjectKey(entries), catalog: entries, field: this),
  );
}

class _Dimensions extends StatefulWidget {
  const _Dimensions({super.key, required this.catalog, required this.field});

  final List<TypeXEntry> catalog;
  final DimensionalTypeXSelector field;

  @override
  State<_Dimensions> createState() => _DimensionsState();
}

class _DimensionsState extends State<_Dimensions> {
  late final _dimensions = DimensionCatalog.fromTypeXEntries(widget.catalog);
  bool _awaitingEmittedValue = false;
  int? _emittedValue;

  String? _selectedScope;
  String? _selectedAlgorithm;
  String? _selectedDataType;
  String? _selectedStructure;

  TypeXEntry? _matchedType;

  @override
  void initState() {
    super.initState();
    _initializeFromValue();
  }

  @override
  void didUpdateWidget(_Dimensions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.field.value != widget.field.value) {
      final echo = _awaitingEmittedValue && widget.field.value == _emittedValue;
      _awaitingEmittedValue = false;
      if (!echo) _initializeFromValue();
    }
  }

  void _initializeFromValue() {
    _selectedScope = null;
    _selectedAlgorithm = null;
    _selectedDataType = null;
    _selectedStructure = null;
    _matchedType = null;
    if (widget.field.value == null) return;

    final entry = widget.catalog
        .where((e) => e.id == widget.field.value)
        .firstOrNull;
    if (entry == null) return;

    final dims = TableTypeDimensions.parse(entry.name);
    if (dims != null) {
      _selectedScope = dims.scope;
      _selectedAlgorithm = dims.algorithm;
      _selectedDataType = dims.dataType;
      _selectedStructure = dims.structure;
      _matchedType = entry;
    }
  }

  void _onDimensionChanged() {
    if (_selectedScope == null ||
        _selectedAlgorithm == null ||
        _selectedDataType == null ||
        _selectedStructure == null) {
      return;
    }

    // Find matching type in catalog
    final targetDims = TableTypeDimensions(
      scope: _selectedScope!,
      algorithm: _selectedAlgorithm!,
      dataType: _selectedDataType!,
      structure: _selectedStructure!,
    );

    final match = widget.catalog.where((entry) {
      final dims = TableTypeDimensions.parse(entry.name);
      return dims?.scope == targetDims.scope &&
          dims?.algorithm == targetDims.algorithm &&
          dims?.dataType == targetDims.dataType &&
          dims?.structure == targetDims.structure;
    }).firstOrNull;

    setState(() {
      _matchedType = match;
    });

    _emittedValue = match?.id;
    _awaitingEmittedValue = true;
    widget.field.onChanged(_emittedValue);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.field.label != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              widget.field.label!,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        if (widget.field.value != null &&
            _matchedType == null &&
            _selectedScope == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Type ${widget.field.value} is unavailable in the catalog.',
            ),
          ),
        _buildDimensionDropdown(
          label: 'Sync Scope',
          value: _selectedScope,
          options: _dimensions.scopes,
          onChanged: (value) {
            setState(() => _selectedScope = value);
            _onDimensionChanged();
          },
        ),
        const SizedBox(height: 12),
        _buildDimensionDropdown(
          label: 'ID Generation Algorithm',
          value: _selectedAlgorithm,
          options: _dimensions.algorithms,
          onChanged: (value) {
            setState(() => _selectedAlgorithm = value);
            _onDimensionChanged();
          },
        ),
        const SizedBox(height: 12),
        _buildDimensionDropdown(
          label: 'ID Data Type',
          value: _selectedDataType,
          options: _dimensions.dataTypes,
          onChanged: (value) {
            setState(() => _selectedDataType = value);
            _onDimensionChanged();
          },
        ),
        const SizedBox(height: 12),
        _buildDimensionDropdown(
          label: 'Table Structure',
          validator: widget.field.validator == null
              ? null
              : (_) => widget.field.validator!(_matchedType?.id),
          value: _selectedStructure,
          options: _dimensions.structures,
          onChanged: (value) {
            setState(() => _selectedStructure = value);
            _onDimensionChanged();
          },
        ),
        if (_matchedType != null) ...[
          const SizedBox(height: 16),
          _buildResultDisplay(),
        ] else if (_selectedScope != null &&
            _selectedAlgorithm != null &&
            _selectedDataType != null &&
            _selectedStructure != null) ...[
          const SizedBox(height: 16),
          _buildInvalidCombinationWarning(),
        ],
      ],
    );
  }

  Widget _buildDimensionDropdown({
    required String label,
    required String? value,
    required List<DimensionOption> options,
    required ValueChanged<String?> onChanged,
    FormFieldValidator<String>? validator,
  }) {
    return DropdownButtonFormField<String>(
      key: ValueKey((label, value)),
      validator: validator,
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: options.map((option) {
        return DropdownMenuItem<String>(
          value: option.value,
          child: Tooltip(
            message: option.description ?? '',
            child: Text(option.label),
          ),
        );
      }).toList(),
      onChanged: widget.field.enabled ? onChanged : null,
    );
  }

  Widget _buildResultDisplay() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        border: Border.all(color: Colors.green),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green.shade700, size: 20),
              const SizedBox(width: 8),
              Text(
                'Valid Type',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.green.shade900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('Type ID: ${_matchedType!.id}'),
          Text('Code: ${_matchedType!.code}'),
          Text('Name: ${_matchedType!.name}'),
        ],
      ),
    );
  }

  Widget _buildInvalidCombinationWarning() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        border: Border.all(color: Colors.orange),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: [
          Icon(Icons.warning, color: Colors.orange.shade700, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'This combination is not available in the catalog. Please choose different dimensions.',
              style: TextStyle(color: Colors.orange.shade900),
            ),
          ),
        ],
      ),
    );
  }
}
