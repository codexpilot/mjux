/// Panel Top Bar component for MJUX native workspace pattern.
///
/// Configurable height title row with title, optional alert badge, and optional trailing button.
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

/// Panel Top Bar - configurable height title row.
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
    this.height = 50.0,
    this.alertBadge,
    this.closeTooltip = 'Close',
    this.trailingAction,
    this.onTrailingAction,
    this.cornerOffsets = EdgeInsets.zero,
    this.sections,
    this.fontSize,
  });

  /// Panel title - always displayed.
  final String title;

  /// Height of the title bar in dp.
  ///
  /// Defaults to 50.0 for backward compatibility.
  final double height;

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
  final double? fontSize;

  /// Physical horizontal intervals in panel-local coordinates.
  final List<Rect>? sections;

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
    final action = trailingAction != null && onTrailingAction != null;
    final gaps = sections;
    return Container(
      height: height,
      color: theme.colorScheme.surface,
      foregroundDecoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: gaps == null
          ? Padding(
              padding: cornerOffsets,
              child: Row(
                children: [
                  Expanded(child: label),
                  if (alertBadge != null) ...[
                    const SizedBox(width: 8),
                    alertBadge!,
                  ],
                  if (action) ...[
                    const SizedBox(width: 16),
                    _buildTrailingButton(context),
                  ],
                ],
              ),
            )
          : _sectionContent(context, gaps, label, action),
    );
  }

  Widget _sectionContent(
    BuildContext context,
    List<Rect> gaps,
    Widget label,
    bool action,
  ) {
    if (gaps.isEmpty) return const SizedBox.shrink();
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final intervals = rtl ? gaps.reversed.toList() : gaps;
    final trailing = intervals.last;
    final extent = trailing.width.clamp(0.0, 48.0);
    final endPad = (trailing.width - extent).clamp(0.0, 12.0);
    final space = [...intervals];
    if (action) {
      final used = extent + endPad;
      space[space.length - 1] = Rect.fromLTWH(
        trailing.left + (rtl ? used : 0),
        0,
        trailing.width - used,
        height,
      );
    }
    final textGap = space.reduce((a, b) => a.width >= b.width ? a : b);
    return Stack(
      children: [
        if (textGap.width > 0)
          Positioned(
            left: textGap.left,
            width: textGap.width,
            top: 0,
            bottom: 0,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: (textGap.width / 4).clamp(0.0, 12.0),
              ),
              child: Row(
                children: [
                  Expanded(child: label),
                  if (alertBadge != null) Flexible(child: alertBadge!),
                ],
              ),
            ),
          ),
        if (action)
          Positioned(
            left: rtl
                ? trailing.left + endPad
                : trailing.right - endPad - extent,
            width: extent,
            top: 0,
            bottom: 0,
            child: _buildTrailingButton(context),
          ),
      ],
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
