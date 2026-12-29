import 'dart:ui' show PointerDeviceKind;

import 'package:jcore/jux.dart';
import 'package:material_ui/material_ui.dart';

import '../localization/message_resolver.dart';
import '../renderer/panel_renderer.dart';

IconData _icon(ActionXIcon icon) => switch (icon) {
  ActionXIcon.refresh => Icons.refresh,
  ActionXIcon.related => Icons.account_tree_outlined,
  ActionXIcon.rules => Icons.rule,
  ActionXIcon.add => Icons.add,
  ActionXIcon.back => Icons.arrow_back,
  ActionXIcon.edit => Icons.edit_outlined,
  ActionXIcon.save => Icons.check,
  ActionXIcon.close => Icons.close,
  ActionXIcon.first => Icons.first_page,
  ActionXIcon.previous => Icons.chevron_left,
  ActionXIcon.next => Icons.chevron_right,
  ActionXIcon.last => Icons.last_page,
};

/// Uses the same action identity and authorization in either panel bar.
Widget actionIconButton(
  BuildContext context,
  PanelView view,
  ActionX action,
  ValueChanged<RendererEvent> emit, {
  Color? color,
}) => SizedBox(
  width: 48,
  child: IconButton(
    key: ValueKey('${view.key}-${action.key}'),
    tooltip: resolveName(
      context,
      action.textReference(panelKey: view.definition.key),
    ),
    color: color,
    icon: Icon(_icon(action.icon), size: 20),
    onPressed: view.canInvoke(action.key)
        ? () => emit(ActionXInvoked(action.key))
        : null,
  ),
);

/// Shared second row of a Panel. Only the middle buttons can scroll.
class ActionBar extends StatelessWidget {
  const ActionBar({
    super.key,
    required this.view,
    required this.emit,
    this.backInTitle = false,
  });

  /// Set when the host already renders [PanelView.back] before the title.
  final bool backInTitle;

  final PanelView view;
  final ValueChanged<RendererEvent> emit;

  @override
  Widget build(BuildContext context) {
    final titleBack = backInTitle ? view.back : null;
    final actions = view.actionBar.where((a) => a != titleBack);
    final middle = actions.toList();
    if (middle.isEmpty) return const SizedBox(height: 48);

    ActionX? take(ActionXPriority priority) {
      final i = middle.indexWhere((a) => a.priority == priority);
      return i < 0 ? null : middle.removeAt(i);
    }

    final back = take(ActionXPriority.pinned);
    final primary = take(ActionXPriority.primary);
    final first = back ?? (middle.isEmpty ? null : middle.removeAt(0));
    final last = primary ?? (middle.isEmpty ? null : middle.removeLast());
    final labels = {
      for (final a in actions)
        a: resolveName(context, a.textReference(panelKey: view.definition.key)),
    };
    final style = Theme.of(context).textTheme.labelLarge!;
    final direction = Directionality.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final locale = Localizations.maybeLocaleOf(context);
    const target = 48.0;
    const padding = 12.0, icon = 20.0, gap = 6.0;
    final sizes = <ActionX, Size>{};
    for (final entry in labels.entries) {
      final painter = TextPainter(
        text: TextSpan(text: entry.value, style: style),
        textDirection: direction,
        textScaler: scaler,
        locale: locale,
        maxLines: 1,
      )..layout();
      sizes[entry.key] = Size(
        2 * padding + icon + gap + painter.width.ceilToDouble(),
        painter.height,
      );
      painter.dispose();
    }

    return SizedBox(
      height: target,
      child: LayoutBuilder(
        builder: (context, box) {
          final edges = [?first, ?last];
          final edgeWidth = edges.fold(0.0, (w, a) => w + sizes[a]!.width);
          final compact =
              edgeWidth + (middle.isEmpty ? 0 : target) > box.maxWidth ||
              edges.any((a) => sizes[a]!.height > box.maxHeight);
          final middleWidth =
              box.maxWidth - (compact ? target * edges.length : edgeWidth);

          Widget button(ActionX action, {bool fixed = false}) {
            final label = labels[action]!;
            final size = sizes[action]!;
            if (fixed
                ? compact
                : size.height > box.maxHeight || size.width > middleWidth) {
              return actionIconButton(context, view, action, emit);
            }
            final key = ValueKey('${view.key}-${action.key}');
            final onPressed = view.canInvoke(action.key)
                ? () => emit(ActionXInvoked(action.key))
                : null;
            final symbol = Icon(_icon(action.icon), size: icon);
            return Tooltip(
              message: label,
              excludeFromSemantics: true,
              child: SizedBox(
                width: size.width,
                child: TextButton(
                  key: key,
                  onPressed: onPressed,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: padding),
                    textStyle: style,
                    minimumSize: const Size(target, target),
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

          final behavior = ScrollConfiguration.of(context);
          return Row(
            children: [
              if (first != null) button(first, fixed: true),
              Expanded(
                child: middle.isEmpty
                    ? const SizedBox.shrink()
                    : ScrollConfiguration(
                        behavior: behavior.copyWith(
                          dragDevices: {
                            ...behavior.dragDevices,
                            PointerDeviceKind.mouse,
                          },
                        ),
                        child: SingleChildScrollView(
                          key: ValueKey('${view.key}-action-scroll'),
                          scrollDirection: Axis.horizontal,
                          primary: false,
                          child: Row(
                            children: [
                              for (final (i, action) in middle.indexed) ...[
                                if (i > 0 &&
                                    action.group != middle[i - 1].group)
                                  const VerticalDivider(
                                    width: 12,
                                    indent: 12,
                                    endIndent: 12,
                                  ),
                                button(action),
                              ],
                            ],
                          ),
                        ),
                      ),
              ),
              if (last != null) button(last, fixed: true),
            ],
          );
        },
      ),
    );
  }
}
