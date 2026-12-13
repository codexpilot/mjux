import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';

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
class DimensionalTypeXSelector extends StatefulWidget {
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

  /// The MetaXDataSource instance for fetching TypeX catalog.
  final MetaXDataSource client;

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
  State<DimensionalTypeXSelector> createState() =>
      _DimensionalTypeXSelectorState();
}

class _DimensionalTypeXSelectorState extends State<DimensionalTypeXSelector> {
  List<TypeXEntry>? _catalog;
  DimensionCatalog? _dimensions;
  bool _loading = false;
  Object? _error;
  int _requestGeneration = 0;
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
    _loadCatalog();
  }

  @override
  void didUpdateWidget(DimensionalTypeXSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.group != widget.group || oldWidget.client != widget.client) {
      _awaitingEmittedValue = false;
      _loadCatalog();
    } else if (oldWidget.value != widget.value) {
      if (_awaitingEmittedValue && widget.value == _emittedValue) {
        _awaitingEmittedValue = false;
      } else {
        _awaitingEmittedValue = false;
        _initializeFromValue();
      }
    }
  }

  Future<void> _loadCatalog() async {
    if (!mounted) return;
    final generation = ++_requestGeneration;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final entries = await widget.client.getTypeXCatalog(group: widget.group);
      final activeCatalog = entries.where((e) => e.isActive).toList();
      final dimensions = DimensionCatalog.fromTypeXEntries(activeCatalog);

      if (mounted && generation == _requestGeneration) {
        setState(() {
          _catalog = activeCatalog;
          _dimensions = dimensions;
          _loading = false;
          _initializeFromValue();
        });
      }
    } catch (error) {
      if (mounted && generation == _requestGeneration) {
        setState(() {
          _error = error;
          _loading = false;
        });
      }
    }
  }

  void _initializeFromValue() {
    _selectedScope = null;
    _selectedAlgorithm = null;
    _selectedDataType = null;
    _selectedStructure = null;
    _matchedType = null;
    if (widget.value == null || _catalog == null) return;

    final entry = _catalog!.where((e) => e.id == widget.value).firstOrNull;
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

    final match = _catalog?.where((entry) {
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
    widget.onChanged(_emittedValue);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return _buildLoadingState();
    if (_error != null) return _buildErrorState();
    if (_dimensions == null) return _buildEmptyState();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.label != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              widget.label!,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        if (widget.value != null &&
            _matchedType == null &&
            _selectedScope == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Type ${widget.value} is unavailable in the catalog.'),
          ),
        _buildDimensionDropdown(
          label: 'Sync Scope',
          value: _selectedScope,
          options: _dimensions!.scopes,
          onChanged: (value) {
            setState(() => _selectedScope = value);
            _onDimensionChanged();
          },
        ),
        const SizedBox(height: 12),
        _buildDimensionDropdown(
          label: 'ID Generation Algorithm',
          value: _selectedAlgorithm,
          options: _dimensions!.algorithms,
          onChanged: (value) {
            setState(() => _selectedAlgorithm = value);
            _onDimensionChanged();
          },
        ),
        const SizedBox(height: 12),
        _buildDimensionDropdown(
          label: 'ID Data Type',
          value: _selectedDataType,
          options: _dimensions!.dataTypes,
          onChanged: (value) {
            setState(() => _selectedDataType = value);
            _onDimensionChanged();
          },
        ),
        const SizedBox(height: 12),
        _buildDimensionDropdown(
          label: 'Table Structure',
          validator: widget.validator == null
              ? null
              : (_) => widget.validator!(_matchedType?.id),
          value: _selectedStructure,
          options: _dimensions!.structures,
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
      onChanged: widget.enabled ? onChanged : null,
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

  Widget _buildLoadingState() {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: widget.label,
        border: const OutlineInputBorder(),
      ),
      child: const SizedBox(
        height: 48,
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        InputDecorator(
          decoration: InputDecoration(
            labelText: widget.label,
            border: const OutlineInputBorder(),
            errorText: 'Failed to load types',
          ),
          child: Text(
            '$_error',
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontSize: 14,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _loadCatalog,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Retry'),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: widget.label,
        border: const OutlineInputBorder(),
      ),
      child: const Text(
        'No types available',
        style: TextStyle(color: Colors.grey, fontSize: 14),
      ),
    );
  }
}
