/// Panel Toolbar component for MJUX native workspace pattern.
///
/// Fixed 50dp command row with Back button and action commands.
/// Uses full pane width without corner offsets.
library;

import 'package:material_ui/material_ui.dart';
import 'package:jcore/jux.dart' as jux;

import '../workspace/dock_geometry.dart' show kPanelBarHeight;

/// Panel Toolbar - fixed 50dp command row.
///
/// Contains:
/// - Back button (optional, when showBack=true, leading position)
/// - Command buttons (right-aligned, FilledButton style)
/// - Overflow menu when the commands do not fit
///
/// Uses full pane width - NO corner offsets applied.
class PanelToolbar extends StatelessWidget {
  /// Creates a Panel Toolbar.
  const PanelToolbar({
    super.key,
    required this.commands,
    this.showBack = false,
    this.onBack,
    this.onCommand,
    this.isEnabled,
  });

  /// Command definitions from PanelDef.
  final List<jux.CommandDef> commands;
  final bool Function(String command)? isEnabled;

  /// Whether to show Back button.
  final bool showBack;

  /// Callback for Back button.
  ///
  /// Required when [showBack] is true.
  final VoidCallback? onBack;

  /// Callback for command button press.
  ///
  /// Receives the command code (e.g., 'refresh', 'create', 'save').
  final void Function(String commandCode)? onCommand;

  /// Maximum commands before showing overflow menu.
  static const int maxVisibleCommands = 4;

  int _visibleCount(BuildContext context, double available) {
    final style = Theme.of(context).textTheme.labelLarge;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    var count = 0;
    for (final command in commands.take(maxVisibleCommands)) {
      final more = count + 1 < commands.length;
      if (more && count + 1 == maxVisibleCommands) break;
      final label = TextPainter.computeWidth(
        text: TextSpan(text: command.label, style: style),
        textDirection: direction,
        textScaler: scaler,
      );
      // Material button padding, minimum width and the gap after the button.
      final width = (label + 48).clamp(64, double.infinity) + 8;
      if (width + (more ? 48 : 0) > available) break;
      available -= width;
      count++;
    }
    return count;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final back = showBack && onBack != null;
        final available = constraints.maxWidth - 32 - (back ? 56 : 0);
        final count = _visibleCount(context, available);
        final visibleCommands = commands.take(count);
        final overflowCommands = commands.skip(count);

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
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Row(
            children: [
              // Back button (leading position when present)
              if (back) ...[
                IconButton(
                  icon: const Icon(Icons.arrow_back),
                  tooltip: 'Back',
                  onPressed: onBack,
                ),
                const SizedBox(width: 8.0),
              ],

              // Spacer to push commands to the right
              const Spacer(),

              // Visible command buttons
              for (final cmd in visibleCommands) ...[
                FilledButton(
                  onPressed:
                      onCommand != null &&
                          (isEnabled?.call(cmd.command) ?? true)
                      ? () => onCommand!(cmd.command)
                      : null,
                  child: Text(cmd.label),
                ),
                const SizedBox(width: 8.0),
              ],

              // Overflow menu for additional commands
              if (overflowCommands.isNotEmpty)
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert),
                  tooltip: 'More commands',
                  onSelected: (commandCode) {
                    if (onCommand != null) {
                      onCommand!(commandCode);
                    }
                  },
                  itemBuilder: (context) => [
                    for (final cmd in overflowCommands)
                      PopupMenuItem<String>(
                        value: cmd.command,
                        enabled: isEnabled?.call(cmd.command) ?? true,
                        child: Text(cmd.label),
                      ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}
