import 'package:jcore/jux.dart';
import 'package:material_ui/material_ui.dart';

import '../localization/message_resolver.dart';
import '../localization/ux_binding.dart';
import 'action_bar.dart';

/// Renders direct panel commands in the same strip as workspace actions.
/// The title owns Back and Close.
class PanelCommandBar extends StatelessWidget {
  const PanelCommandBar({
    super.key,
    required this.panelKey,
    required this.commands,
    required this.onCommand,
    this.isEnabled,
    this.collectionView,
    this.currentPreference,
    this.onViewPreferenceChanged,
  });

  final String panelKey;
  final List<CommandDef> commands;
  final ValueChanged<String> onCommand;
  final bool Function(String)? isEnabled;
  final CollectionView? collectionView;
  final Object? currentPreference;
  final ValueChanged<Object>? onViewPreferenceChanged;

  @override
  Widget build(BuildContext context) {
    final parent = UxBindingScope.maybeOf(context)?.target;
    final modes = collectionView?.modes;
    final preference = currentPreference ?? collectionView?.defaultMode;
    final select = onViewPreferenceChanged;
    final primary = commands
        .where((c) => c.command == 'save' || c.command == 'edit')
        .firstOrNull;

    PanelControl control(CommandDef command) {
      final name = command.command;
      final text = resolveText(
        context,
        command.textReference(panelKey: panelKey),
      );
      final onTap = (isEnabled?.call(name) ?? true)
          ? () => onCommand(name)
          : null;
      final icon = switch (name) {
        'refresh' => Icons.refresh,
        'edit' => Icons.edit_outlined,
        'create' => Icons.add,
        'related' => Icons.account_tree_outlined,
        'cancel' => Icons.close,
        'save' => Icons.check,
        _ => Icons.play_arrow_outlined,
      };
      return (
        label: text.name,
        button: UxAction(
          target: parent?.append(['command', name]),
          text: text,
          onTap: onTap,
          child: IconButton(
            key: ValueKey('$panelKey-$name'),
            tooltip: text.tooltip ?? text.name,
            icon: Icon(icon, size: 20),
            onPressed: onTap,
          ),
        ),
      );
    }

    final controls = [
      for (final c in commands)
        if (c.command == 'refresh') control(c),
      if (modes != null && modes.length > 1 && select != null)
        collectionViewControl<Object>(
          context,
          panel: panelKey,
          key: const ValueKey('collection.mode'),
          modes: modes,
          preference: preference is int ? preference : null,
          value: (mode) => mode ?? 'auto',
          onSelected: select,
        ),
      for (final c in commands)
        if (c.command != 'refresh' && c != primary) control(c),
      if (primary != null) control(primary),
    ];
    if (controls.isEmpty) return const SizedBox(height: 50);
    return ActionStrip(
      panel: panelKey,
      pinPrimary: primary != null,
      controls: controls,
    );
  }
}
