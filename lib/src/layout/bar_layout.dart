import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:jcore/data.dart' show Numeric;
import 'package:jcore/jux.dart';
import 'package:material_ui/material_ui.dart';

import '../workspace/dock_geometry.dart';
import '../workspace/workspace_layout_defaults.dart';
import '../workspace/workspace_layout_preferences.dart';

/// The window's capacity is computed before a Surface splits into Panels.
/// Each nested layout also fits its children to its own, possibly smaller width.
class WorkspaceBars extends InheritedWidget {
  const WorkspaceBars({
    super.key,
    required this.bar,
    required this.capacity,
    this.geometry,
    this.requested = const WorkspaceLayoutDefaults(),
    this.preferences,
    required super.child,
  });

  final WorkspaceBar bar;
  final int capacity;
  final DockGeometry? geometry;
  final WorkspaceLayoutDefaults requested;
  final WorkspaceLayoutPreferences? preferences;

  /// Raise the active panel minimum without changing its JCore definition,
  /// the enclosing surface, or any individual field's layout request.
  IBar panelBar(IBar panel) {
    final columns = math.max(panel.minCol, requested.minCol);
    final span = panel.span < bar.span ? bar.span : panel.span;
    if (columns == panel.minCol && span == panel.span) return panel;
    return Bar(
      minCol: columns,
      span: span,
      weight: panel.weight,
      behaviour: panel.behaviour,
      alignment: panel.alignment,
      anchor: panel.anchor,
      collapseOrder: panel.collapseOrder,
    );
  }

  static WorkspaceBars? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WorkspaceBars>();

  @override
  bool updateShouldNotify(WorkspaceBars oldWidget) =>
      bar != oldWidget.bar ||
      capacity != oldWidget.capacity ||
      requested != oldWidget.requested ||
      preferences != oldWidget.preferences ||
      geometry != oldWidget.geometry;
}

/// A Panel in a Surface, or a control in a Panel. Use stable child keys when
/// the set of items changes. Omitted requests wrap and share space equally.
class BarItem {
  const BarItem({this.bar, required this.child});

  final IBar? bar;
  final Widget child;
}

/// Lays out JUX requests in reading order without replacing children on reflow.
/// Bounded height is shared by the rows. In a scrolling body each row takes
/// the height of its tallest control.
class BarLayout extends StatefulWidget {
  const BarLayout({super.key, required this.children}) : _fillSingle = false;

  /// The active route owns the viewport even when it has no growth weight.
  BarLayout.active({super.key, required IBar bar, required Widget child})
    : children = [BarItem(bar: bar, child: child)],
      _fillSingle = true;

  final bool _fillSingle;

  final List<BarItem> children;

  /// Reveal a collapsed field when the surrounding Form reports an error.
  static void reveal(BuildContext context) {
    context.findAncestorStateOfType<_BarLayoutState>()?._reveal();
  }

  @override
  State<BarLayout> createState() => _BarLayoutState();
}

class _BarLayoutState extends State<BarLayout> {
  bool _expanded = false;
  static final _one = Numeric('1');

  void _reveal() {
    if (!_expanded) setState(() => _expanded = true);
  }

  @override
  Widget build(BuildContext context) {
    final workspace = WorkspaceBars.maybeOf(context);
    final implicit = Bar(
      span: workspace?.bar.span,
      behaviour: BarBehaviour.wrap,
      weight: _one,
    );
    final bars = [for (final item in widget.children) item.bar ?? implicit];
    return LayoutBuilder(
      builder: (context, box) {
        assert(box.hasBoundedWidth, 'BarLayout requires a finite width.');
        final plan = _Plan(
          bars,
          box.maxWidth,
          workspace?.capacity,
          expanded: _expanded,
          fillSingle: widget._fillSingle,
        );
        final body = SingleChildScrollView(
          primary: false,
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: plan.width,
            child: _Rows(
              plan: plan,
              direction: Directionality.of(context),
              children: [
                for (final (i, item) in widget.children.indexed)
                  Visibility(
                    key: item.child.key == null
                        ? null
                        : ValueKey(item.child.key),
                    visible: _expanded || !plan.hidden.contains(i),
                    maintainState: true,
                    child: item.child,
                  ),
              ],
            ),
          ),
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (box.hasBoundedHeight) Expanded(child: body) else body,
            if (plan.hidden.isNotEmpty)
              TextButton.icon(
                onPressed: () => setState(() => _expanded = !_expanded),
                icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
                label: Text(_expanded ? 'Show less' : 'More details'),
              ),
          ],
        );
      },
    );
  }
}

/// Fit the current row before distributing its surplus. A wrap starts a new
/// row. For keep items, release optional siblings first, then allow horizontal
/// scrolling if the remaining minimums cannot fit.
class _Plan {
  _Plan(
    this.bars,
    this.available,
    int? capacity, {
    required this.expanded,
    required this.fillSingle,
  }) : width = available {
    var row = <int>[];
    var extent = 0.0;
    var units = 0;
    bool over({double addedWidth = 0, int addedUnits = 0}) =>
        extent + addedWidth > available + precisionErrorTolerance ||
        (capacity != null && units + addedUnits > capacity);
    void finish() {
      if (row.isEmpty) return;
      // A keep row can exceed the window's capacity even when its minimums
      // physically fit (e.g. three 160 dp items at 599 dp). Scroll in units
      // of the viewport so only the permitted number fits at one time.
      if (row.length > 1 &&
          capacity != null &&
          capacity > 0 &&
          units > capacity) {
        extent = 0;
        for (final i in row) {
          minimums[i] = math.max(
            minimums[i],
            available * bars[i].minCol / capacity,
          );
          extent += minimums[i];
        }
      }
      rows.add(row);
      width = math.max(width, extent);
      row = [];
      extent = 0;
      units = 0;
    }

    for (final (index, bar) in bars.indexed) {
      final minimum = minimums[index];
      if (bar.behaviour == BarBehaviour.wrap &&
          row.isNotEmpty &&
          over(addedWidth: minimum, addedUnits: bar.minCol)) {
        finish();
      }
      row.add(index);
      extent += minimum;
      units += bar.minCol;
      while (over()) {
        int? first;
        for (final i in row) {
          if (bars[i].behaviour != BarBehaviour.collapse) continue;
          if (first == null ||
              (bars[i].collapseOrder ?? 0) < (bars[first].collapseOrder ?? 0)) {
            first = i;
          }
        }
        if (first == null) break;
        row.remove(first);
        hidden.add(first);
        extent -= minimums[first];
        units -= bars[first].minCol;
      }
    }
    finish();
    if (expanded) {
      for (final i in hidden.toList()..sort()) {
        rows.add([i]);
        width = math.max(width, minimums[i]);
      }
    }
  }

  final bool expanded;
  final bool fillSingle;
  final double available;
  final List<IBar> bars;
  late final minimums = [
    for (final bar in bars) bar.minimumExtentDp.toNum().toDouble(),
  ];
  late final weights = [for (final bar in bars) bar.weight.toNum().toDouble()];
  final rows = <List<int>>[];
  final hidden = <int>{};
  double width;

  Iterable<({int index, double start, double width})> slots(
    List<int> row,
  ) sync* {
    if (fillSingle) {
      yield (index: row.single, start: 0.0, width: width);
      return;
    }
    final extra = math.max(
      0.0,
      available - row.fold<double>(0, (v, i) => v + minimums[i]),
    );
    final total = row.fold<double>(0, (v, i) => v + weights[i]);
    var slack = total == 0 ? extra : 0.0;
    var start = 0.0;
    for (final i in row) {
      final bar = bars[i];
      var extent = minimums[i];
      if (total > 0) extent += extra * (weights[i] / total);
      if (slack > 0 && bar.anchor.contains(BarAnchor.end)) {
        if (bar.anchor.contains(BarAnchor.start)) {
          extent += slack;
        } else {
          start += slack;
        }
        slack = 0;
      }
      yield (index: i, start: start, width: extent);
      start += extent;
    }
  }
}

// Keep a flat element tree. Moving an editor to another run must not reset
// selection, IME composition, focus, validators or its StateRouter listener.
class _Rows extends MultiChildRenderObjectWidget {
  const _Rows({
    required this.plan,
    required this.direction,
    required super.children,
  });
  final _Plan plan;
  final TextDirection direction;

  @override
  _RenderRows createRenderObject(BuildContext context) =>
      _RenderRows(plan, direction);

  @override
  void updateRenderObject(BuildContext context, _RenderRows renderObject) {
    renderObject
      ..plan = plan
      ..direction = direction
      ..markNeedsLayout();
  }
}

class _BarParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderRows extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _BarParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _BarParentData> {
  _RenderRows(this.plan, this.direction);

  _Plan plan;
  TextDirection direction;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _BarParentData) {
      child.parentData = _BarParentData();
    }
  }

  @override
  void performLayout() {
    final children = getChildrenAsList();
    final bounded = constraints.hasBoundedHeight;
    final height = bounded && plan.rows.isNotEmpty
        ? constraints.maxHeight / plan.rows.length
        : double.infinity;
    var top = 0.0;

    for (final row in plan.rows) {
      final slots = plan.slots(row).toList();
      var rowHeight = bounded ? height : 0.0;
      for (final slot in slots) {
        final i = slot.index;
        final bar = plan.bars[i];
        final child = children[i];
        child.layout(
          BoxConstraints(
            minWidth: bar.alignment.horizontal == BarAlign.stretch
                ? slot.width
                : 0,
            maxWidth: slot.width,
            maxHeight: height,
          ),
          parentUsesSize: true,
        );
        rowHeight = math.max(rowHeight, child.size.height);
      }
      for (final slot in slots) {
        final i = slot.index;
        final bar = plan.bars[i];
        final child = children[i];
        final pinTop = bar.anchor.contains(BarAnchor.top);
        final pinBottom = bar.anchor.contains(BarAnchor.bottom);
        final vertical = pinTop == pinBottom
            ? bar.alignment.vertical
            : pinTop
            ? BarAlign.start
            : BarAlign.end;
        if (vertical == BarAlign.stretch && child.size.height != rowHeight) {
          child.layout(
            child.constraints.copyWith(
              minHeight: rowHeight,
              maxHeight: rowHeight,
            ),
            parentUsesSize: true,
          );
        }
        final start =
            slot.start +
            _offset(bar.alignment.horizontal, slot.width - child.size.width);
        final x = direction == TextDirection.ltr
            ? start
            : plan.width - start - child.size.width;
        final y = top + _offset(vertical, rowHeight - child.size.height);
        (child.parentData! as BoxParentData).offset = Offset(x, y);
      }
      top += rowHeight;
    }
    if (!plan.expanded) {
      for (final i in plan.hidden) {
        children[i].layout(
          BoxConstraints(
            maxWidth: plan.width,
            maxHeight: constraints.maxHeight,
          ),
        );
      }
    }
    size = constraints.constrain(Size(plan.width, top));
  }

  double _offset(BarAlign align, double space) => switch (align) {
    BarAlign.end => space,
    BarAlign.center => space / 2,
    _ => 0,
  };

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
