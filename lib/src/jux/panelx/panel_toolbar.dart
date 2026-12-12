/// Panel Toolbar component for MJUX native workspace pattern.
///
/// Fixed 60dp command row with Back button and action commands.
/// Uses full pane width without corner offsets.
library;

import 'package:material_ui/material_ui.dart';
import 'package:jcore/jux.dart' as jux;

/// Panel Toolbar - fixed 60dp command row.
///
/// Contains:
/// - Back button (optional, when showBack=true, leading position)
/// - Command buttons (right-aligned, FilledButton style)
/// - Overflow menu (when >4 commands)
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
  });

  /// Command definitions from PanelDef.
  final List<jux.CommandDef> commands;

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Split commands if we exceed max visible
    final visibleCommands = commands.length > maxVisibleCommands
        ? commands.take(maxVisibleCommands - 1).toList()
        : commands;
    final overflowCommands = commands.length > maxVisibleCommands
        ? commands.skip(maxVisibleCommands - 1).toList()
        : <jux.CommandDef>[];

    return Container(
      height: 60.0,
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
          if (showBack && onBack != null) ...[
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
              onPressed: onCommand != null ? () => onCommand!(cmd.command) : null,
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
                    child: Text(cmd.label),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
