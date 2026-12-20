import '../localization/message_resolver.dart';
import '../localization/ux_binding.dart';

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
    builder: (entries) => _buildDropdown(context, entries),
  );

  Widget _buildDropdown(BuildContext context, List<TypeXEntry> entries) {
    final value = this.value;
    final missing = value != null && !entries.any((entry) => entry.id == value);
    return UxNativeControl(
      target: UxBindingScope.maybeOf(context)?.target.append(['choose']),
      child: DropdownButtonFormField<int>(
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
              child: Text(
                resolveSharedMessage(
                  context,
                  'type.unavailable',
                  fallback: 'Type {id} (unavailable)',
                  args: {'id': '$value'},
                ),
              ),
            ),
          for (final entry in entries)
            DropdownMenuItem(
              value: entry.id,
              child: Builder(
                builder: (context) {
                  final name = resolveSharedMessage(
                    context,
                    'type.$group.option.${entry.id}',
                    fallback: entry.name,
                  );
                  return Text(showId ? '${entry.id} - $name' : name);
                },
              ),
            ),
        ],
        onChanged: enabled ? onChanged : null,
        validator: validator,
      ),
    );
  }
}
