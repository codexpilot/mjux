import 'package:jcore/jux.dart' as jux;
import 'package:jcore/metax.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'type_catalog_builder.dart';

/// A dimensional selector for TypeX with multi-axis coordinate selection.
///
/// Supports two modes:
/// 1. Legacy mode (group 4 table types): Hardcoded 4-axis selector with parsed names
/// 2. Dimension set mode: Generic resolver-based selector with configurable styles
///
/// For dimension set mode, supports three presentation styles:
/// - dropdown: Single-choice dropdown per axis
/// - combo: Searchable combo box per axis
/// - buttons: Horizontal scrollable button row per axis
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
    this.dimensionSet,
    this.dimensionStyle,
    this.dimensionPins,
    this.pinValues,
  });

  final ITypeSource client;

  /// The currently selected TypeX ID.
  final int? value;

  /// The TypeX group to fetch.
  final int group;

  /// Callback invoked when a valid type combination is selected.
  final ValueChanged<int?> onChanged;

  /// Optional label for the form field group.
  final String? label;

  /// Whether the selectors are enabled (default: true).
  final bool enabled;

  /// Optional validator for form validation.
  final String? Function(int?)? validator;

  /// Optional dimension set definition for new resolver-based mode.
  final jux.DimensionSet? dimensionSet;

  /// Optional presentation style hint ('dropdown', 'combo', 'buttons').
  /// If null, automatically chooses based on option count.
  final String? dimensionStyle;

  /// Optional pin configuration mapping axis keys to field keys.
  final Map<String, String>? dimensionPins;

  /// Optional pin values from other fields.
  final Map<String, String>? pinValues;

  @override
  Widget build(BuildContext context) => TypeCatalogBuilder(
    source: client,
    group: group,
    label: label,
    dimensional: dimensionSet == null, // Legacy mode uses name filter
    builder: (entries) => dimensionSet != null
        ? _DimensionSetSelector(
            key: ObjectKey((entries, dimensionSet)),
            catalog: entries,
            field: this,
          )
        : _Dimensions(
            key: ObjectKey(entries),
            catalog: entries,
            field: this,
          ),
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

/// Dimension set-based selector using DimensionResolver.
class _DimensionSetSelector extends StatefulWidget {
  const _DimensionSetSelector({
    super.key,
    required this.catalog,
    required this.field,
  });

  final List<TypeXEntry> catalog;
  final DimensionalTypeXSelector field;

  @override
  State<_DimensionSetSelector> createState() => _DimensionSetSelectorState();
}

class _DimensionSetSelectorState extends State<_DimensionSetSelector> {
  final _resolver = jux.DimensionResolver();
  final _preferences = <String, String>{};
  final _focusNode = FocusNode();
  bool _awaitingEmittedValue = false;
  int? _emittedValue;

  @override
  void initState() {
    super.initState();
    _initializeFromValue();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(_DimensionSetSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    final valueChanged = oldWidget.field.value != widget.field.value;
    final pinsChanged = !_mapEquals(oldWidget.field.pinValues, widget.field.pinValues);
    
    if (valueChanged) {
      final echo = _awaitingEmittedValue && widget.field.value == _emittedValue;
      _awaitingEmittedValue = false;
      if (!echo) _initializeFromValue();
    } else if (pinsChanged) {
      // Pin values changed (e.g., QueryX target_kind changed)
      // Reinitialize to clear incompatible preferences
      _initializeFromValue();
    }
  }

  bool _mapEquals(Map<String, String>? a, Map<String, String>? b) {
    if (identical(a, b)) return true;
    if (a == null || b == null) return a == b;
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (a[key] != b[key]) return false;
    }
    return true;
  }

  void _initializeFromValue() {
    _preferences.clear();
    // Preferences will be initialized from draft ID by the resolver
  }

  jux.DimensionResolution _resolve() {
    final activeIds = widget.catalog.map((e) => e.id).toSet();
    return _resolver.resolve(
      dimensionSet: widget.field.dimensionSet!,
      activeIds: activeIds,
      draftId: widget.field.value,
      preferences: _preferences,
      pinValues: widget.field.pinValues,
    );
  }

  void _onAxisChanged(String axisKey, String optionKey) {
    setState(() {
      _preferences[axisKey] = optionKey;
    });
    // Don't emit automatically - only "Use type" button should emit
  }

  void _onUseType() {
    final resolution = _resolve();
    // Only emit if resolution is unique AND different from current value
    if (resolution.isUnique && resolution.resolvedId != widget.field.value) {
      _emittedValue = resolution.resolvedId;
      _awaitingEmittedValue = true;
      widget.field.onChanged(_emittedValue);
    }
  }

  @override
  Widget build(BuildContext context) {
    final resolution = _resolve();
    final dimSet = widget.field.dimensionSet!;

    return Focus(
      focusNode: _focusNode,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          // Escape key: discard pending choices and reinitialize
          setState(() {
            _initializeFromValue();
          });
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Column(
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
        if (widget.field.value != null && resolution.catalogMismatch)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Type ${widget.field.value} is unavailable in the catalog.',
              style: TextStyle(color: Colors.orange.shade700),
            ),
          ),
        for (var i = 0; i < dimSet.axes.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          _buildAxis(dimSet.axes[i], resolution.axes[i]),
        ],
        if (resolution.isUnique) ...[
          const SizedBox(height: 16),
          _buildResultDisplay(resolution),
        ] else if (resolution.isComplete && !resolution.isUnique) ...[
          const SizedBox(height: 16),
          _buildInvalidCombinationWarning(),
        ],
      ],
      ),
    );
  }

  Widget _buildAxis(jux.DimensionAxis axisDef, jux.AxisResolution resolution) {
    if (resolution.isPinned || resolution.isForced) {
      return _buildLockedAxis(axisDef, resolution);
    }

    // Determine style: explicit > field-level > axis-level > automatic
    final style = widget.field.dimensionStyle ??
        axisDef.style ??
        _determineAutomaticStyle(resolution.availableOptions, axisDef.label);

    return switch (style) {
      'dropdown' => _buildDropdownAxis(axisDef, resolution),
      'combo' => _buildComboAxis(axisDef, resolution),
      'buttons' => _buildButtonsAxis(axisDef, resolution),
      _ => _buildDropdownAxis(axisDef, resolution), // fallback
    };
  }

  String _determineAutomaticStyle(List<String> options, String label) {
    // Use buttons if 4 or fewer options and all labels fit in one row
    if (options.length <= 4) {
      // Simple heuristic: if total label length suggests they fit, use buttons
      final totalLength = options.fold<int>(
        0,
        (sum, opt) {
          final option = widget.field.dimensionSet!.axes
              .expand((a) => a.options)
              .firstWhere((o) => o.key == opt);
          return sum + option.label.length;
        },
      );
      if (totalLength < 60) return 'buttons';
    }
    return 'dropdown';
  }

  Widget _buildLockedAxis(
    jux.DimensionAxis axisDef,
    jux.AxisResolution resolution,
  ) {
    final option = axisDef.options.firstWhere(
      (o) => o.key == resolution.selectedOption,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          axisDef.label,
          style: Theme.of(context).textTheme.labelMedium,
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            children: [
              Icon(
                resolution.isPinned ? Icons.link : Icons.lock,
                size: 16,
                color: Colors.grey.shade600,
              ),
              const SizedBox(width: 8),
              Text(
                option.label,
                style: TextStyle(color: Colors.grey.shade700),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownAxis(
    jux.DimensionAxis axisDef,
    jux.AxisResolution resolution,
  ) {
    return DropdownButtonFormField<String>(
      key: ValueKey((axisDef.key, resolution.selectedOption)),
      initialValue: resolution.selectedOption,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: axisDef.label,
        border: const OutlineInputBorder(),
      ),
      items: resolution.availableOptions.map((optKey) {
        final option = axisDef.options.firstWhere((o) => o.key == optKey);
        return DropdownMenuItem<String>(
          value: option.key,
          child: Text(option.label),
        );
      }).toList(),
      onChanged: widget.field.enabled
          ? (value) => value != null ? _onAxisChanged(axisDef.key, value) : null
          : null,
    );
  }

  Widget _buildComboAxis(
    jux.DimensionAxis axisDef,
    jux.AxisResolution resolution,
  ) {
    // Searchable combo box using Autocomplete
    return Autocomplete<String>(
      key: ValueKey((axisDef.key, resolution.selectedOption)),
      initialValue: resolution.selectedOption != null
          ? TextEditingValue(
              text: axisDef.options
                  .firstWhere((o) => o.key == resolution.selectedOption)
                  .label,
            )
          : const TextEditingValue(),
      optionsBuilder: (textEditingValue) {
        final query = textEditingValue.text.toLowerCase();
        return resolution.availableOptions.where((optKey) {
          final option = axisDef.options.firstWhere((o) => o.key == optKey);
          return option.label.toLowerCase().contains(query);
        });
      },
      displayStringForOption: (optKey) {
        final option = axisDef.options.firstWhere((o) => o.key == optKey);
        return option.label;
      },
      onSelected: widget.field.enabled
          ? (value) => _onAxisChanged(axisDef.key, value)
          : null,
      fieldViewBuilder: (context, controller, focusNode, onSubmitted) {
        return TextFormField(
          controller: controller,
          focusNode: focusNode,
          decoration: InputDecoration(
            labelText: axisDef.label,
            border: const OutlineInputBorder(),
            suffixIcon: const Icon(Icons.arrow_drop_down),
          ),
          enabled: widget.field.enabled,
        );
      },
    );
  }

  Widget _buildButtonsAxis(
    jux.DimensionAxis axisDef,
    jux.AxisResolution resolution,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          axisDef.label,
          style: Theme.of(context).textTheme.labelMedium,
        ),
        const SizedBox(height: 4),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < resolution.availableOptions.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                _buildOptionButton(
                  axisDef,
                  resolution,
                  resolution.availableOptions[i],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOptionButton(
    jux.DimensionAxis axisDef,
    jux.AxisResolution resolution,
    String optKey,
  ) {
    final option = axisDef.options.firstWhere((o) => o.key == optKey);
    final isSelected = resolution.selectedOption == optKey;

    return ChoiceChip(
      label: Text(option.label),
      selected: isSelected,
      onSelected: widget.field.enabled
          ? (selected) {
              if (selected) _onAxisChanged(axisDef.key, optKey);
            }
          : null,
    );
  }

  Widget _buildResultDisplay(jux.DimensionResolution resolution) {
    final entry = widget.catalog
        .firstWhere((e) => e.id == resolution.resolvedId);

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
              Expanded(
                child: Text(
                  'Resolved Type: ${entry.name}',
                  style: TextStyle(
                    color: Colors.green.shade900,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          if (widget.field.enabled) ...[
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: _onUseType,
              icon: const Icon(Icons.done, size: 18),
              label: const Text('Use type'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
              ),
            ),
          ],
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
