import 'package:jcore/jux.dart';
import 'package:material_ui/material_ui.dart';

import '../localization/message_resolver.dart';
import '../renderer/panel_renderer.dart';

IconData _icon(PanelCommandIcon icon) => switch (icon) {
  PanelCommandIcon.refresh => Icons.refresh,
  PanelCommandIcon.add => Icons.add,
  PanelCommandIcon.back => Icons.arrow_back,
  PanelCommandIcon.edit => Icons.edit_outlined,
  PanelCommandIcon.save => Icons.check,
  PanelCommandIcon.close => Icons.close,
};

/// The host reserves the row even if the placement has no current commands.
class PanelCommandBar extends StatelessWidget {
  const PanelCommandBar({super.key, required this.view, required this.emit});

  final PanelView view;
  final ValueChanged<RendererEvent> emit;

  @override
  Widget build(BuildContext context) {
    final commands = view.toolbar.toList();
    if (commands.isEmpty) return const SizedBox.shrink();
    final primary =
        commands
            .where((c) => c.priority == PanelCommandPriority.primary)
            .firstOrNull ??
        commands
            .where((c) => c.priority == PanelCommandPriority.secondary)
            .firstOrNull;
    final style = Theme.of(context).textTheme.labelLarge!;
    final labels = {
      for (final c in commands)
        c: resolveName(
          context,
          c.definition.textReference(panelKey: view.definition.key),
        ),
    };
    // Use the same insets, typography and text scale for measurement and painting.
    const target = 48.0, padding = 12.0, icon = 20.0, gap = 6.0, divider = 12.0;
    final widths = <PanelCommand, double>{};
    var labelHeight = 0.0;
    for (final c in commands) {
      final painter = TextPainter(
        text: TextSpan(text: labels[c], style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
        maxLines: 1,
      )..layout();
      widths[c] = padding * 2 + icon + gap + painter.width.ceilToDouble();
      if (painter.height > labelHeight) labelHeight = painter.height;
      painter.dispose();
    }

    void invoke(PanelCommand c) => emit(CommandInvoked(c.command));
    ValueKey<String> key(PanelCommand c) =>
        ValueKey('${view.key}-${c.command}');
    return LayoutBuilder(
      builder: (context, box) {
        final direct = commands.toList();
        final more = <PanelCommand>[];
        bool separate(int i) => i > 0 && direct[i].group != direct[i - 1].group;
        bool fits() {
          var width = more.isEmpty ? 0.0 : target;
          for (final (i, c) in direct.indexed) {
            width += widths[c]! + (separate(i) ? divider : 0);
          }
          return width <= box.maxWidth && labelHeight <= box.maxHeight;
        }

        while (!fits()) {
          final i = direct.lastIndexWhere(
            (c) => c != primary && c.priority == PanelCommandPriority.secondary,
          );
          if (i < 0) break;
          more.insert(0, direct.removeAt(i));
        }
        final compact = !fits();
        Widget button(PanelCommand c) {
          final action = view.canInvoke(c.command) ? () => invoke(c) : null;
          final label = labels[c]!;
          final symbol = Icon(_icon(c.icon), size: icon);
          if (compact) {
            return SizedBox(
              width: target,
              child: IconButton(
                key: key(c),
                tooltip: label,
                onPressed: action,
                icon: symbol,
              ),
            );
          }
          return Tooltip(
            message: label,
            excludeFromSemantics: true,
            child: SizedBox(
              width: widths[c],
              child: TextButton(
                key: key(c),
                onPressed: action,
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(horizontal: padding),
                  textStyle: style,
                ),
                child: Row(
                  children: [
                    symbol,
                    const SizedBox(width: gap),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return Row(
          children: [
            for (final (i, c) in direct.indexed) ...[
              if (separate(i))
                const VerticalDivider(
                  width: divider,
                  indent: 12,
                  endIndent: 12,
                ),
              button(c),
            ],
            if (more.isNotEmpty)
              SizedBox(
                width: target,
                child: PopupMenuButton<VoidCallback>(
                  key: ValueKey('${view.key}-more'),
                  tooltip: resolveName(
                    context,
                    UxTextReference.single('command.more', 'More commands'),
                  ),
                  icon: const Icon(Icons.more_horiz),
                  // Capture the renderer that opened the menu. A rebuilt
                  // button must never dispatch its predecessor's choice.
                  onSelected: (invoke) => invoke(),
                  itemBuilder: (context) => [
                    for (final (i, c) in more.indexed) ...[
                      if (i > 0 && more[i - 1].group != c.group)
                        const PopupMenuDivider(),
                      PopupMenuItem(
                        key: key(c),
                        value: () => invoke(c),
                        enabled: view.canInvoke(c.command),
                        child: Row(
                          children: [
                            Icon(_icon(c.icon), size: icon),
                            const SizedBox(width: gap),
                            Flexible(child: Text(labels[c]!)),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
