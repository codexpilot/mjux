/// Panel Top Bar component for MJUX native workspace pattern.
///
/// Title row with a 50 dp minimum with title, optional alert badge, and optional trailing button.
/// Applies corner offsets to keep clear of universal buttons (Navigation and Account).
library;

import '../localization/message_resolver.dart';
import '../localization/ux_binding.dart';

import 'package:material_ui/material_ui.dart';

/// Optional trailing button type for Panel Top Bar.
enum PanelTopBarAction {
  /// Close button - requests dismissal of the panel.
  close,

  /// Change mode button - requests mode change for the panel.
  changeMode,
}

/// Panel Top Bar - auto-sized title row.
///
/// Contains:
/// - Title (always present, ellipsis overflow)
/// - Alert badge (optional, shows beside title)
/// - Trailing button (optional: Close XOR Change mode, never both)
///
/// Corner offsets reserve space for universal buttons (Navigation/Account).
/// The row can grow beyond 50 dp for larger text.
class PanelTopBar extends StatelessWidget {
  /// Creates a Panel Top Bar.
  const PanelTopBar({
    super.key,
    required this.title,
    this.alertBadge,
    this.leading,
    this.inlineActions,
    this.closeTooltip = 'Close',
    this.trailingAction,
    this.onTrailingAction,
    this.cornerOffsets = EdgeInsets.zero,
    this.fontSize,
  });

  /// Panel title - always displayed.
  final String title;
  final Widget? leading;
  final Widget? inlineActions;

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
  /// Applied to the Row content padding.
  final EdgeInsets cornerOffsets;

  /// Optional custom font size for title.
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final label = Semantics(
      header: true,
      identifier: UxBindingScope.maybeOf(context)?.target
          .append(['title'])
          .encoded,
      child: Text(
        title,
        style: theme.textTheme.titleLarge?.copyWith(
          fontSize: fontSize,
          color: theme.colorScheme.onSurface,
        ),
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
      ),
    );

    final hasAction = trailingAction != null && onTrailingAction != null;

    return Container(
      constraints: const BoxConstraints(minHeight: 50),
      color: theme.colorScheme.surface,
      foregroundDecoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Padding(
        padding: cornerOffsets,
        child: Row(
          children: [
            ?leading,
            Expanded(child: label),
            if (alertBadge != null) ...[const SizedBox(width: 8), alertBadge!],
            ?inlineActions,
            if (hasAction) ...[
              const SizedBox(width: 16),
              SizedBox.square(
                dimension: 48,
                child: _buildTrailingButton(context),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTrailingButton(BuildContext context) {
    switch (trailingAction!) {
      case PanelTopBarAction.close:
        return UxNativeControl(
          target: UxBindingScope.maybeOf(context)?.target
              .append(['command', trailingAction!.name]),
          child: IconButton(
            icon: const Icon(Icons.close),
            tooltip: resolveSharedMessage(
              context,
              'panel.close',
              fallback: closeTooltip,
            ),
            onPressed: onTrailingAction,
          ),
        );
      case PanelTopBarAction.changeMode:
        return UxNativeControl(
          target: UxBindingScope.maybeOf(context)?.target
              .append(['command', trailingAction!.name]),
          child: IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: resolveSharedMessage(
              context,
              'panel.mode',
              fallback: 'Change mode',
            ),
            onPressed: onTrailingAction,
          ),
        );
    }
  }
}
