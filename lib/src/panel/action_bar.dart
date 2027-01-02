import 'dart:ui' show PointerDeviceKind;

import 'package:jcore/jux.dart';
import 'package:material_ui/material_ui.dart';

import '../localization/message_resolver.dart';
import '../renderer/panel_renderer.dart';
import 'collection_controls.dart';

IconData _icon(ActionXIcon icon) => switch (icon) {
  ActionXIcon.refresh => Icons.refresh,
  ActionXIcon.related => Icons.account_tree_outlined,
  ActionXIcon.rules => Icons.rule,
  ActionXIcon.add => Icons.add,
  ActionXIcon.back => Icons.arrow_back,
  ActionXIcon.edit => Icons.edit_outlined,
  ActionXIcon.save => Icons.check,
  ActionXIcon.close => Icons.close,
  ActionXIcon.more => Icons.more_horiz,
};

typedef PanelControl = ({String label, Widget button});

/// Supplies the resolved host or metadata policy to nested action strips.
class ActionStripScope extends InheritedWidget {
  const ActionStripScope({
    super.key,
    required this.inline,
    required this.setEditorWidth,
    required this.config,
    required super.child,
  });

  final bool inline;
  final ValueChanged<double> setEditorWidth;
  final PanelActionBarConfig config;

  @override
  bool updateShouldNotify(ActionStripScope oldWidget) =>
      inline != oldWidget.inline ||
      config.showLabels != oldWidget.config.showLabels;
}

/// All panel kinds share the same target size, fixed slots and overflow.
class ActionStrip extends StatelessWidget {
  const ActionStrip({
    super.key,
    required this.panel,
    required this.controls,
    this.showLabels = false,
    this.pinPrimary = false,
  });

  final String panel;
  final List<PanelControl> controls;
  final bool showLabels;

  /// Non-collection primary commands occupy the last slot. Keep this target
  /// visible when space permits, even if secondary commands must scroll.
  final bool pinPrimary;

  static const target = 48.0;
  static const fixedLimit = 5;
  static double minimumWidth(int count) =>
      target * count.clamp(0, fixedLimit + 1);

  static double labelHeight(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall!;
    return (MediaQuery.textScalerOf(context).scale(style.fontSize!) *
                (style.height ?? 1.4))
            .ceilToDouble() +
        4;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // On a very narrow split keep at least one whole target for overflow.
      final scope = context
          .dependOnInheritedWidgetOfExactType<ActionStripScope>();
      final capacity = box.hasBoundedWidth
          ? (box.maxWidth / target).floor()
          : controls.length;
      final fixed =
          !box.hasBoundedWidth ||
              (controls.length <= capacity && controls.length <= fixedLimit)
          ? controls.length
          : (capacity - 1).clamp(0, fixedLimit);
      final pinEnd =
          pinPrimary && (fixed >= 2 || fixed == 1 && controls.length == 1);
      final leading = pinEnd ? fixed - 1 : fixed;
      final overflow = controls.length - fixed;
      final labels =
          (scope?.config.showLabels ?? showLabels) &&
          box.maxHeight >= target + labelHeight(context);
      final slotWidth = labels && controls.isNotEmpty
          ? (box.maxWidth / controls.length.clamp(1, fixedLimit + 1)).clamp(
              target,
              112.0,
            )
          : target;
      Widget slot(PanelControl control) {
        final button = SizedBox.square(
          dimension: target,
          child: control.button,
        );
        if (!labels) return button;
        return SizedBox(
          width: slotWidth,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              button,
              ExcludeSemantics(
                child: SizedBox(
                  height: labelHeight(context),
                  child: Text(
                    control.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              ),
            ],
          ),
        );
      }

      final behavior = ScrollConfiguration.of(context);
      return Row(
        children: [
          for (final control in controls.take(leading)) slot(control),
          if (overflow > 0)
            Expanded(
              child: ScrollConfiguration(
                behavior: behavior.copyWith(
                  dragDevices: {
                    ...behavior.dragDevices,
                    PointerDeviceKind.mouse,
                  },
                ),
                child: SingleChildScrollView(
                  key: ValueKey('$panel-action-scroll'),
                  scrollDirection: Axis.horizontal,
                  primary: false,
                  child: Row(
                    children: [
                      for (final control
                          in controls.skip(leading).take(overflow))
                        slot(control),
                    ],
                  ),
                ),
              ),
            ),
          if (pinEnd) ...[
            if (overflow == 0 && scope?.inline != true && box.hasBoundedWidth)
              const Spacer(),
            slot(controls.last),
          ],
        ],
      );
    },
  );
}

/// The same authorized actions are mounted inline or below the heading.
class ActionBar extends StatefulWidget {
  const ActionBar({super.key, required this.view, required this.emit});

  final PanelView view;
  final ValueChanged<RendererEvent> emit;

  bool get _hasViewMenu => view.collectionPage != null || view.canChangeView;

  int get count =>
      view.actionBar.length + view.actionMenus.length + (_hasViewMenu ? 1 : 0);

  @override
  State<ActionBar> createState() => _ActionBarState();
}

class _ActionBarState extends State<ActionBar> {
  _QueryTool? _tool;

  void _setTool(_QueryTool? tool) {
    if (!mounted) return;
    setState(() => _tool = tool);
    // Remeasure the editor separately from the icon row it replaces.
    final width = switch (tool) {
      _QueryTool.filter => 6 * ActionStrip.target,
      _QueryTool.search => 4 * ActionStrip.target,
      null => 0.0,
    };
    context.getInheritedWidgetOfExactType<ActionStripScope>()?.setEditorWidth(
      width,
    );
  }

  void _open(_QueryTool tool) {
    if (!mounted) return;
    final page = widget.view.collectionPage;
    if (page == null) return;
    _setTool(tool);
    if (tool == _QueryTool.search && page.query.filterField != null) {
      widget.emit(ChangeCollection(page.query.forField(null)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final emit = widget.emit;
    final page = view.collectionPage;
    if (page != null && _tool != null) {
      return CollectionQueryEditor(
        view: view,
        emit: emit,
        filtering: _tool == _QueryTool.filter,
        onClose: () => _setTool(null),
      );
    }
    final color = Theme.of(context).colorScheme.primary;
    PanelControl action(ActionX a) {
      final text = resolveText(
        context,
        a.textReference(panelKey: view.definition.key),
      );
      final press = view.canInvoke(a.key)
          ? () => emit(ActionXInvoked(a.key))
          : null;
      return (
        label: text.name,
        button: UxAction(
          target: null,
          text: text,
          onTap: press,
          child: IconButton(
            key: ValueKey('${view.key}-${a.key}'),
            tooltip: text.tooltip ?? text.name,
            color: color,
            icon: Icon(_icon(a.icon), size: 20),
            onPressed: press,
          ),
        ),
      );
    }

    PanelControl menu(PanelActionMenu definition, List<ActionX> items) {
      final label = resolveName(
        context,
        definition.textReference(view.definition.key),
      );
      return (
        label: label,
        button: PopupMenuButton<VoidCallback>(
          key: ValueKey('${view.key}-menu-${definition.key}'),
          tooltip: label,
          position: PopupMenuPosition.under,
          icon: Icon(_icon(definition.icon), size: 20, color: color),
          onSelected: (invoke) => invoke(),
          itemBuilder: (_) => [
            for (final a in items)
              PopupMenuItem<VoidCallback>(
                key: ValueKey('${view.key}-${a.key}'),
                enabled: view.canInvoke(a.key),
                // Retain the originating binding. BoundPanel checks the live
                // owner, visit and grant again when the popup closes.
                value: () => emit(ActionXInvoked(a.key)),
                child: Text(
                  resolveName(
                    context,
                    a.textReference(panelKey: view.definition.key),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    final remaining = view.actionBar;
    final collection = view.definition.uix == UIX.collectionPanel;
    final refresh = remaining.where((a) => a.key == 'refresh').firstOrNull;
    final primary = collection
        ? null
        : remaining
              .where((a) => a.priority == ActionXPriority.primary)
              .firstOrNull;
    return ActionStrip(
      panel: view.key,
      pinPrimary: primary != null,
      showLabels: view.actionBarConfig.showLabels,
      controls: [
        if (refresh != null && refresh != primary) action(refresh),
        if (widget._hasViewMenu)
          collectionViewControl<ChangeCollectionView>(
            context,
            key: ValueKey('${view.key}-mode'),
            panel: view.key,
            modes: view.canChangeView ? view.availableViews : const [],
            query: page?.query,
            tools: page == null
                ? null
                : (
                    search: () => _open(_QueryTool.search),
                    filter: () => _open(_QueryTool.filter),
                  ),
            preference: view.viewPreference,
            value: ChangeCollectionView.new,
            onSelected: emit,
          ),
        for (final entry in view.actionMenus.entries)
          menu(entry.key, entry.value),
        for (final a in remaining)
          if (a != refresh && a != primary) action(a),
        if (primary != null) action(primary),
      ],
    );
  }
}

enum _QueryTool { search, filter }

/// ActionX and direct commands share one localized, permission-limited menu.
PanelControl collectionViewControl<T>(
  BuildContext context, {
  required Key key,
  required String panel,
  required Iterable<int> modes,
  required int? preference,
  required T Function(int?) value,
  required ValueChanged<T> onSelected,
  CollectionQuery? query,
  ({VoidCallback search, VoidCallback filter})? tools,
}) {
  final color = Theme.of(context).colorScheme.primary;
  final tooltip = resolveSharedMessage(
    context,
    'collection.changeView',
    fallback: 'Change view',
  );
  String label(int? mode) {
    if (mode == null) {
      return resolveSharedMessage(
        context,
        'collection.autoView',
        fallback: 'Auto',
      );
    }
    final name = CollectionViewMode.name(mode);
    return resolveSharedMessage(
      context,
      'collection.${name.toLowerCase()}',
      fallback: name,
    );
  }

  return (
    label: tooltip,
    button: PopupMenuButton<T>(
      key: key,
      position: PopupMenuPosition.under,
      tooltip: tooltip,
      icon: Badge(
        isLabelVisible:
            query != null &&
            (query.filter.trim().isNotEmpty || query.sortBy != null),
        child: Icon(
          switch (preference) {
            CollectionViewMode.list => Icons.view_list_outlined,
            CollectionViewMode.grid => Icons.grid_view_outlined,
            CollectionViewMode.table => Icons.table_chart_outlined,
            CollectionViewMode.carousel => Icons.view_carousel_outlined,
            _ => Icons.view_quilt_outlined,
          },
          color: color,
          size: 20,
        ),
      ),
      onSelected: onSelected,
      itemBuilder: (_) => [
        if (modes.isNotEmpty)
          for (final mode in <int?>[null, ...modes.toSet()])
            CheckedPopupMenuItem<T>(
              key: ValueKey('$panel-view-${mode ?? "auto"}'),
              value: value(mode),
              checked: mode == preference,
              child: Text(label(mode)),
            ),
        if (tools != null) ...[
          if (modes.isNotEmpty) const PopupMenuDivider(),
          for (final (name, fallback, icon, open) in [
            ('search', 'Search', Icons.search, tools.search),
            ('filter', 'Filter', Icons.filter_list, tools.filter),
          ])
            PopupMenuItem<T>(
              key: ValueKey('$panel-open-$name'),
              onTap: open,
              child: Row(
                children: [
                  Icon(icon, size: 20),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      resolveSharedMessage(
                        context,
                        'collection.$name',
                        fallback: fallback,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    ),
  );
}
