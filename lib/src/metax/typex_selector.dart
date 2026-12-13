import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';

/// A dropdown selector for TypeX catalog entries.
///
/// Fetches and displays TypeX entries for a specific group:
/// - Group 4: Table types (for TableX ttx field)
/// - Group 6: Model types (for ModelX mtx field)
///
/// Handles loading, error, and empty states automatically.
class TypeXSelector extends StatefulWidget {
  const TypeXSelector({
    super.key,
    required this.client,
    required this.group,
    required this.onChanged,
    this.value,
    this.label,
    this.enabled = true,
    this.showId = true,
    this.validator,
  });

  /// The MetaXDataSource instance for fetching TypeX catalog.
  final MetaXDataSource client;

  /// The currently selected TypeX ID.
  final int? value;

  /// The TypeX group to fetch (4 for tables, 6 for models).
  final int group;

  /// Callback invoked when the selection changes.
  final ValueChanged<int?> onChanged;

  /// Optional label for the form field.
  final String? label;

  /// Whether the selector is enabled (default: true).
  final bool enabled;

  /// Use the catalog's ID and name, or just the human-readable name.
  final bool showId;

  /// Optional validator for form validation.
  final String? Function(int?)? validator;

  @override
  State<TypeXSelector> createState() => _TypeXSelectorState();
}

class _TypeXSelectorState extends State<TypeXSelector> {
  List<TypeXEntry>? _entries;
  Object? _error;
  bool _loading = true;
  int _requestGeneration = 0;

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  @override
  void didUpdateWidget(TypeXSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reload if client or group changed
    if (oldWidget.client != widget.client || oldWidget.group != widget.group) {
      _loadCatalog();
    }
  }

  Future<void> _loadCatalog() async {
    final generation = ++_requestGeneration;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final allEntries = await widget.client.getTypeXCatalog(
        group: widget.group,
      );
      // Filter to show only active types
      final activeEntries = allEntries.where((e) => e.isActive).toList();
      if (mounted && generation == _requestGeneration) {
        setState(() {
          _entries = activeEntries;
          _loading = false;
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

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return _buildLoadingState();
    }

    if (_error != null) {
      return _buildErrorState();
    }

    if (_entries == null || _entries!.isEmpty) {
      return _buildEmptyState();
    }

    return _buildDropdown();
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

  Widget _buildDropdown() {
    final value = widget.value;
    final missing =
        value != null && !_entries!.any((entry) => entry.id == value);
    return DropdownButtonFormField<int>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: widget.label,
        border: const OutlineInputBorder(),
      ),
      items: [
        if (missing)
          DropdownMenuItem(
            value: value,
            enabled: false,
            child: Text('Type $value (unavailable)'),
          ),
        for (final entry in _entries!)
          DropdownMenuItem(
            value: entry.id,
            child: Text(widget.showId ? entry.displayName : entry.name),
          ),
      ],
      onChanged: widget.enabled ? widget.onChanged : null,
      validator: widget.validator,
    );
  }
}
