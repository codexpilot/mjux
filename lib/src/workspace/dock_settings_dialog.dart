/// Dock settings dialog for user-configurable navigation placement.
///
/// Provides a modal dialog for selecting dock placement preference with
/// contextual warnings when non-recommended options are chosen.
library;

import 'package:material_ui/material_ui.dart';

import 'dock_placement.dart';
import 'workspace_size_class.dart';

/// Modal dialog for changing workspace dock placement.
///
/// Presents radio buttons for all placement options (Auto, Left rail, Right rail,
/// Bottom bar, Hidden drawer) and shows a warning when the user selects a side
/// rail on a Compact screen (<600dp).
///
/// Changes are applied immediately via the [onPlacementChanged] callback and
/// persisted to SharedPreferences by the caller.
class DockSettingsDialog extends StatefulWidget {
  const DockSettingsDialog({
    super.key,
    required this.currentPlacement,
    required this.currentSizeClass,
    required this.onPlacementChanged,
  });

  /// Current dock placement preference.
  final DockPlacement currentPlacement;

  /// Current workspace size class (for warning display).
  final WorkspaceSizeClass currentSizeClass;

  /// Callback when placement is changed and confirmed.
  final Future<void> Function(DockPlacement) onPlacementChanged;

  @override
  State<DockSettingsDialog> createState() => _DockSettingsDialogState();
}

class _DockSettingsDialogState extends State<DockSettingsDialog> {
  late DockPlacement _selectedPlacement;

  @override
  void initState() {
    super.initState();
    _selectedPlacement = widget.currentPlacement;
  }

  bool get _showCompactWarning {
    // Show warning when Compact size class with side rail selected
    return widget.currentSizeClass == WorkspaceSizeClass.compact &&
        (_selectedPlacement == DockPlacement.leftRail ||
            _selectedPlacement == DockPlacement.rightRail);
  }

  String _getPlacementLabel(DockPlacement placement) {
    switch (placement) {
      case DockPlacement.auto:
        return 'Auto (Recommended)';
      case DockPlacement.leftRail:
        return 'Left Rail';
      case DockPlacement.rightRail:
        return 'Right Rail';
      case DockPlacement.bottomBar:
        return 'Bottom Bar';
      case DockPlacement.hiddenDrawer:
        return 'Hidden Drawer';
    }
  }

  String _getPlacementDescription(DockPlacement placement) {
    switch (placement) {
      case DockPlacement.auto:
        return 'Adapts to window size and reading direction';
      case DockPlacement.leftRail:
        return 'Icon-only rail on the physical left';
      case DockPlacement.rightRail:
        return 'Icon-only rail on the physical right';
      case DockPlacement.bottomBar:
        return 'Horizontal navigation at bottom';
      case DockPlacement.hiddenDrawer:
        return 'Menu opens a drawer from the leading edge';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AlertDialog(
      title: const Text('Dock Settings'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Choose navigation placement',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              // Placement options
              // Note: Using deprecated groupValue/onChanged API until material_ui
              // provides stable RadioGroup replacement
              ...DockPlacement.values.map((placement) {
                return RadioListTile<DockPlacement>(
                  title: Text(_getPlacementLabel(placement)),
                  subtitle: Text(_getPlacementDescription(placement)),
                  value: placement,
                  groupValue: _selectedPlacement,
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _selectedPlacement = value;
                      });
                    }
                  },
                );
              }),
              // Warning for compact + rail
              if (_showCompactWarning) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: colorScheme.onErrorContainer,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Using a side rail on screens below 600dp may feel cramped. '
                          'Consider using Bottom bar or Hidden drawer instead.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () async {
            // Save and apply immediately
            await widget.onPlacementChanged(_selectedPlacement);
            if (context.mounted) {
              Navigator.of(context).pop();
            }
          },
          child: const Text('Apply'),
        ),
      ],
    );
  }
}
