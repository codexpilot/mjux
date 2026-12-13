import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';

import 'type_catalog_builder.dart';

/// A dropdown selector for TypeX catalog entries.
///
/// Fetches and displays TypeX entries for a specific group:
/// - Group 4: Table types (for TableX ttx field)
/// - Group 6: Model types (for ModelX mtx field)
///
/// Handles loading, error, and empty states automatically.
class TypeXSelector extends StatelessWidget {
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

  final ITypeSource client;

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
  Widget build(BuildContext context) => TypeCatalogBuilder(
    source: client,
    group: group,
    label: label,
    builder: _buildDropdown,
  );

  Widget _buildDropdown(List<TypeXEntry> entries) {
    final value = this.value;
    final missing = value != null && !entries.any((entry) => entry.id == value);
    return DropdownButtonFormField<int>(
      key: ValueKey(value),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: [
        if (missing)
          DropdownMenuItem(
            value: value,
            enabled: false,
            child: Text('Type $value (unavailable)'),
          ),
        for (final entry in entries)
          DropdownMenuItem(
            value: entry.id,
            child: Text(showId ? entry.displayName : entry.name),
          ),
      ],
      onChanged: enabled ? onChanged : null,
      validator: validator,
    );
  }
}
