/// Panel Top Bar component for MJUX native workspace pattern.
///
/// Fixed 50dp title row with title, optional alert badge, and optional trailing button.
/// Applies corner offsets to keep clear of universal buttons (Navigation and Account).
library;

import 'package:material_ui/material_ui.dart';

import '../workspace/dock_geometry.dart' show kPanelBarHeight;

/// Optional trailing button type for Panel Top Bar.
enum PanelTopBarAction {
  /// Close button - requests dismissal of the panel.
  close,

  /// Change mode button - requests mode change for the panel.
  changeMode,
}

/// Panel Top Bar - fixed 50dp title row.
///
/// Contains:
/// - Title (always present, ellipsis overflow)
/// - Alert badge (optional, shows beside title)
/// - Trailing button (optional: Close XOR Change mode, never both)
///
/// Corner offsets reserve space for universal buttons (Navigation/Account).
/// Only the Row content is padded, not the Container itself.
class PanelTopBar extends StatelessWidget {
  /// Creates a Panel Top Bar.
  const PanelTopBar({
    super.key,
    required this.title,
    this.alertBadge,
    this.closeTooltip = 'Close',
    this.trailingAction,
    this.onTrailingAction,
    this.cornerOffsets = EdgeInsets.zero,
  });

  /// Panel title - always displayed.
  final String title;
  final String closeTooltip;

  /// Optional alert badge widget shown beside title.
  ///
  /// Independent of Workspace Account notifications.
  final Widget? alertBadge;

  /// Optional trailing action button type.
  ///
  /// Choose Close or Change mode, never both. Null means no button.
  final PanelTopBarAction? trailingAction;

  /// Callback for trailing action button.
  ///
  /// Required when [trailingAction] is set.
  final VoidCallback? onTrailingAction;

  /// Corner offsets from DockGeometry to keep clear of universal buttons.
  ///
  /// Typically 50dp left for Navigation, 50dp right for Account.
  /// Applied only to the Row content, not the Container.
  final EdgeInsets cornerOffsets;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      height: kPanelBarHeight,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.outlineVariant,
            width: 1.0,
          ),
        ),
      ),
      child: Padding(
        padding: cornerOffsets,
        child: Row(
          children: [
            // Title with ellipsis overflow
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),

            // Optional alert badge
            if (alertBadge != null) ...[
              const SizedBox(width: 8.0),
              alertBadge!,
            ],

            // Optional trailing button (Close or Change mode, never both)
            if (trailingAction != null && onTrailingAction != null) ...[
              const SizedBox(width: 16.0),
              _buildTrailingButton(context),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTrailingButton(BuildContext context) {
    switch (trailingAction!) {
      case PanelTopBarAction.close:
        return IconButton(
          icon: const Icon(Icons.close),
          tooltip: closeTooltip,
          onPressed: onTrailingAction,
        );
      case PanelTopBarAction.changeMode:
        return IconButton(
          icon: const Icon(Icons.edit_outlined),
          tooltip: 'Change mode',
          onPressed: onTrailingAction,
        );
    }
  }
}
