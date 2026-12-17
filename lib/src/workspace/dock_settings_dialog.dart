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
/// The caller receives only confirmed changes and resets.
class DockSettingsDialog extends StatefulWidget {
  const DockSettingsDialog({
    super.key,
    required this.currentPlacement,
    required this.currentUseSafeArea,
    required this.currentBarHeights,
    required this.currentSizeClass,
    required this.onPlacementChanged,
    required this.onUseSafeAreaChanged,
    required this.onBarHeightsChanged,
    this.sideDockBlockedThrough,
    this.defaultThickness = 50,
    this.defaultBarHeights = const BarHeights(),
    this.onResetBarHeights,
    this.onResetNavigation,
    this.onResetPositions,
    this.onResetAll,
    this.defaultPlacement = DockPlacement.auto,
    this.defaultUseSafeArea = true,
  });

  /// Current dock placement preference.
  final DockPlacement currentPlacement;

  /// Current safe area preference for dock and buttons.
  final bool currentUseSafeArea;

  /// Current bar heights configuration.
  final BarHeights currentBarHeights;

  /// Current workspace size class (for warning display).
  final int currentSizeClass;

  /// Exclusive side docking threshold when the current bounds block rails.
  final double? sideDockBlockedThrough;
  final double defaultThickness;
  final BarHeights defaultBarHeights;
  final Future<void> Function()? onResetBarHeights;
  final Future<void> Function()? onResetNavigation;
  final Future<void> Function()? onResetPositions;
  final Future<void> Function()? onResetAll;
  final DockPlacement defaultPlacement;
  final bool defaultUseSafeArea;

  /// Callback when placement is changed and confirmed.
  final Future<void> Function(DockPlacement) onPlacementChanged;

  /// Callback when useSafeArea is changed and confirmed.
  final Future<void> Function(bool) onUseSafeAreaChanged;

  /// Callback when bar heights are changed and confirmed.
  final Future<void> Function(BarHeights) onBarHeightsChanged;

  @override
  State<DockSettingsDialog> createState() => _DockSettingsDialogState();
}

class _DockSettingsDialogState extends State<DockSettingsDialog> {
  late DockPlacement _selectedPlacement;
  late bool _selectedUseSafeArea;
  late BarHeights _selectedBarHeights;
  bool _resetBarHeights = false;
  bool _resetNavigation = false;
  bool _resetPositions = false;
  bool _resetAll = false;
  bool _applying = false;

  @override
  void initState() {
    super.initState();
    _selectedPlacement = widget.currentPlacement;
    _selectedUseSafeArea = widget.currentUseSafeArea;
    _selectedBarHeights = widget.currentBarHeights;
  }

  bool get _showCompactWarning {
    // Show warning when Compact size class with side rail selected
    return widget.sideDockBlockedThrough == null &&
        widget.currentSizeClass == WorkspaceSizeClass.compact &&
        _selectedPlacement.isSide;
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
    final blocked = widget.sideDockBlockedThrough;
    final unavailable =
        blocked != null &&
        _selectedPlacement.isSide &&
        !(_resetNavigation && _selectedPlacement == widget.defaultPlacement);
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
              if (blocked != null)
                Text(
                  'Side rails require a window wider than ${blocked % 1 == 0 ? blocked.toInt() : blocked} dp. '
                  'A saved rail uses the bottom bar until the window is wider.',
                ),
              const SizedBox(height: 8),
              SwitchListTile(
                title: const Text('Use Safe Area'),
                subtitle: Text(
                  _selectedUseSafeArea
                      ? 'Dock and buttons stay inside safe area'
                      : 'Dock and buttons can extend to window edges',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                value: _selectedUseSafeArea,
                onChanged: (value) {
                  setState(() => _selectedUseSafeArea = value);
                },
              ),
              const SizedBox(height: 16),
              Text('Bar Dimensions', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              _buildDimensionSlider(
                label: 'Dock Thickness',
                value:
                    _selectedBarHeights.dockThickness ??
                    widget.defaultThickness,
                min: 32.0,
                max: 72.0,
                onChanged: (value) {
                  setState(() {
                    _selectedBarHeights = _selectedBarHeights.copyWith(
                      dockThickness: value,
                    );
                  });
                },
              ),
              _buildDimensionSlider(
                label: 'Title Bar Height',
                value: _selectedBarHeights.titleBarHeight,
                min: 36.0,
                max: 80.0,
                onChanged: (value) {
                  setState(() {
                    _selectedBarHeights = _selectedBarHeights.copyWith(
                      titleBarHeight: value,
                    );
                  });
                },
              ),
              _buildDimensionSlider(
                label: 'Toolbar Height',
                value: _selectedBarHeights.toolbarHeight,
                min: 36.0,
                max: 80.0,
                onChanged: (value) {
                  setState(() {
                    _selectedBarHeights = _selectedBarHeights.copyWith(
                      toolbarHeight: value,
                    );
                  });
                },
              ),
              _buildDimensionSlider(
                label: 'Title Font Size',
                unit: 'sp',
                value:
                    _selectedBarHeights.titleFontSize ??
                    theme.textTheme.titleLarge?.fontSize ??
                    22,
                min: 12,
                max: 36,
                onChanged: (value) => setState(() {
                  _selectedBarHeights = _selectedBarHeights.copyWith(
                    titleFontSize: value,
                  );
                }),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: () => setState(() {
                    _selectedBarHeights = widget.defaultBarHeights;
                    _resetBarHeights = true;
                  }),
                  child: const Text('Reset bar dimensions'),
                ),
              ),
              const SizedBox(height: 8),
              RadioGroup<DockPlacement>(
                groupValue: _selectedPlacement,
                onChanged: (value) {
                  if (value != null) setState(() => _selectedPlacement = value);
                },
                child: Column(
                  children: [
                    for (final placement in DockPlacement.values)
                      RadioListTile<DockPlacement>(
                        enabled: blocked == null || !placement.isSide,
                        title: Text(_getPlacementLabel(placement)),
                        subtitle: Text(_getPlacementDescription(placement)),
                        value: placement,
                      ),
                  ],
                ),
              ),
              if (widget.onResetNavigation != null)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: () => setState(() {
                      _resetNavigation = true;
                      _selectedPlacement = widget.defaultPlacement;
                      _selectedUseSafeArea = widget.defaultUseSafeArea;
                    }),
                    child: const Text('Reset navigation'),
                  ),
                ),
              if (widget.onResetPositions != null || widget.onResetAll != null)
                Wrap(
                  children: [
                    if (widget.onResetPositions != null)
                      TextButton(
                        onPressed: _resetPositions || _resetAll
                            ? null
                            : () => setState(() => _resetPositions = true),
                        child: const Text('Reset positions'),
                      ),
                    if (widget.onResetAll != null)
                      TextButton(
                        onPressed: () => setState(() {
                          _resetAll = _resetNavigation = _resetBarHeights =
                              true;
                          _selectedPlacement = widget.defaultPlacement;
                          _selectedUseSafeArea = widget.defaultUseSafeArea;
                          _selectedBarHeights = widget.defaultBarHeights;
                        }),
                        child: const Text('Reset all'),
                      ),
                  ],
                ),
              if (_resetAll || _resetPositions)
                Text(
                  _resetAll
                      ? 'Apply to clear all saved workspace settings.'
                      : 'Apply to restore the three button positions.',
                ),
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
          onPressed: unavailable || _applying
              ? null
              : () async {
                  // Leave inherited defaults untouched unless the user edits.
                  setState(() => _applying = true);
                  if (_resetAll) {
                    await widget.onResetAll!();
                  } else {
                    if (_resetPositions) await widget.onResetPositions!();
                    if (_resetNavigation) await widget.onResetNavigation!();
                  }
                  if (_selectedPlacement !=
                      (_resetNavigation
                          ? widget.defaultPlacement
                          : widget.currentPlacement)) {
                    await widget.onPlacementChanged(_selectedPlacement);
                  }
                  if (_selectedUseSafeArea !=
                      (_resetNavigation
                          ? widget.defaultUseSafeArea
                          : widget.currentUseSafeArea)) {
                    await widget.onUseSafeAreaChanged(_selectedUseSafeArea);
                  }
                  if (_resetBarHeights && widget.onResetBarHeights != null) {
                    if (!_resetAll) await widget.onResetBarHeights!();
                    if (_selectedBarHeights != widget.defaultBarHeights) {
                      await widget.onBarHeightsChanged(_selectedBarHeights);
                    }
                  } else if (_selectedBarHeights != widget.currentBarHeights) {
                    await widget.onBarHeightsChanged(_selectedBarHeights);
                  }
                  if (context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
          child: const Text('Apply'),
        ),
      ],
    );
  }

  Widget _buildDimensionSlider({
    required String label,
    String unit = 'dp',
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: Text(label)),
            Text('${value.round()} $unit'),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: (max - min).round(),
          onChanged: onChanged,
        ),
      ],
    );
  }
}
