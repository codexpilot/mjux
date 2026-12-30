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

typedef PanelControl = ({String label, Widget button});

/// Supplies the resolved host or metadata policy to nested action strips.
class ActionStripScope extends InheritedWidget {
  const ActionStripScope({
    super.key,
    required this.inline,
    required this.config,
    required super.child,
  });

  final bool inline;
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
class ActionBar extends StatelessWidget {
  const ActionBar({
    super.key,
    required this.view,
    required this.emit,
    this.backInTitle = false,
    this.queryControls = const [],
  });

  final bool backInTitle;
  final PanelView view;
  final ValueChanged<RendererEvent> emit;
  final List<PanelControl> queryControls;

  Iterable<ActionX> get _actions =>
      view.actionBar.where((a) => !backInTitle || a != view.back);

  int get count =>
      _actions.length + queryControls.length + (view.canChangeView ? 1 : 0);

  @override
  Widget build(BuildContext context) {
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

    final remaining = _actions.toList();
    // Keep New in the fixed group before optional record navigation.
    final refresh = remaining.where((a) => a.key == 'refresh').firstOrNull;
    final create = remaining.where((a) => a.key == 'create').firstOrNull;
    // A standalone bar can still own Back. Keep that pinned navigation
    // target ahead of secondary actions when the strip is very narrow.
    final primary =
        view.definition.uix == UIX.collectionPanel ||
            remaining.contains(view.back)
        ? null
        : remaining
              .where((a) => a.priority == ActionXPriority.primary)
              .firstOrNull;
    if (primary != null) remaining.remove(primary);
    return ActionStrip(
      panel: view.key,
      pinPrimary: primary != null,
      showLabels: view.actionBarConfig.showLabels,
      controls: [
        if (refresh != null && refresh != primary) action(refresh),
        if (view.canChangeView)
          collectionViewControl<ChangeCollectionView>(
            context,
            key: ValueKey('${view.key}-mode'),
            panel: view.key,
            modes: view.availableViews,
            preference: view.viewPreference,
            value: ChangeCollectionView.new,
            onSelected: emit,
          ),
        ...queryControls,
        if (create != null && create != primary) action(create),
        for (final a in remaining)
          if (a != refresh && a != create) action(a),
        if (primary != null) action(primary),
      ],
    );
  }
}

/// ActionX and direct commands share one localized, permission-limited menu.
PanelControl collectionViewControl<T>(
  BuildContext context, {
  required Key key,
  required String panel,
  required Iterable<int> modes,
  required int? preference,
  required T Function(int?) value,
  required ValueChanged<T> onSelected,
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
      icon: Icon(
        switch (preference) {
          CollectionViewMode.list => Icons.view_list_outlined,
          CollectionViewMode.grid => Icons.grid_view_outlined,
          CollectionViewMode.table => Icons.table_chart_outlined,
          _ => Icons.view_quilt_outlined,
        },
        color: color,
        size: 20,
      ),
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final mode in <int?>[null, ...modes.toSet()])
          CheckedPopupMenuItem<T>(
            key: ValueKey('$panel-view-${mode ?? "auto"}'),
            value: value(mode),
            checked: mode == preference,
            child: Text(label(mode)),
          ),
      ],
    ),
  );
}
