import '../localization/message_resolver.dart';
import '../localization/ux_binding.dart';
import '../localization/jux_localization_scope.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart'
    show KeyDownEvent, KeyRepeatEvent, LogicalKeyboardKey;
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
    this.panelPreferences,
    required super.child,
  });

  final WorkspaceBar bar;
  final int capacity;
  final DockGeometry? geometry;
  final WorkspaceLayoutDefaults requested;
  final WorkspaceLayoutPreferences? preferences;
  final PanelLayoutPreferences? panelPreferences;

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
      panelPreferences != oldWidget.panelPreferences ||
      geometry != oldWidget.geometry;
}

/// A Panel in a Surface, or a control in a Panel. Use stable child keys when
/// the set of items changes. Omitted requests wrap and share space equally.
class BarItem {
  const BarItem({
    this.bar,
    this.layoutKey,
    this.textRef,
    this.lockWidth = false,
    this.visible = true,
    required this.child,
  });

  final IBar? bar;

  /// In a resizable Surface row, keep this Panel at its Bar minimum even
  /// when the user previously saved a split involving this column.
  final bool lockWidth;

  /// Stable key for a resizable Panel. Required when [BarLayout.resizable].
  final String? layoutKey;
  final UxTextReference? textRef;

  /// Temporarily hides a Panel while retaining its element state and weight.
  final bool visible;
  final Widget child;
}

/// Physical origin of a direct Panel within its resizable Surface row.
class PanelPlacement extends InheritedWidget {
  const PanelPlacement({super.key, required this.left, required super.child});

  final double left;

  static PanelPlacement? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PanelPlacement>();

  @override
  bool updateShouldNotify(PanelPlacement oldWidget) => left != oldWidget.left;
}

/// Lays out JUX requests in reading order without replacing children on reflow.
/// Bounded height is shared by the rows. In a scrolling body each row takes
/// the height of its tallest control.
class BarLayout extends StatefulWidget {
  const BarLayout({
    super.key,
    required this.children,
    this.resizable = false,
    this.surfaceKey,
    this.initialWeights,
    this.onWeightsChanged,
  }) : _fillSingle = false,
       assert(
         !resizable ||
             (surfaceKey != null && surfaceKey != '' && children.length > 1),
         'Resizable Panels require a Surface key and Panel keys.',
       );

  /// The active route owns the viewport even when it has no growth weight.
  BarLayout.active({super.key, required IBar bar, required Widget child})
    : children = [BarItem(bar: bar, child: child)],
      resizable = false,
      surfaceKey = null,
      initialWeights = null,
      onWeightsChanged = null,
      _fillSingle = true;

  final bool _fillSingle;

  final List<BarItem> children;

  /// Enables saved split weights and dividers between direct children.
  final bool resizable;

  /// Stable owning Surface key used to scope this row's saved weights.
  final String? surfaceKey;

  /// In-memory weights supplied by an owning Surface when no preference store
  /// is available. The owner can keep them while this row is temporarily
  /// removed from the visible layout.
  final Map<String, double>? initialWeights;

  /// Reports committed in-memory weights or `null` when reset.
  final ValueChanged<Map<String, double>?>? onWeightsChanged;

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
    if (widget.resizable) {
      assert(widget.surfaceKey != null && widget.surfaceKey!.isNotEmpty);
      assert(widget.children.length > 1);
      assert(
        widget.children.every((item) => item.layoutKey?.isNotEmpty == true),
      );
      assert(
        widget.children.map((item) => item.layoutKey).toSet().length ==
            widget.children.length,
        'Resizable Panel keys must be unique.',
      );
      return _ResizableBarLayout(
        surfaceKey: widget.surfaceKey!,
        children: widget.children,
        initialWeights: widget.initialWeights,
        onWeightsChanged: widget.onWeightsChanged,
      );
    }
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

class _ResizableBarLayout extends StatefulWidget {
  const _ResizableBarLayout({
    required this.surfaceKey,
    required this.children,
    this.initialWeights,
    this.onWeightsChanged,
  });

  final String surfaceKey;
  final List<BarItem> children;
  final Map<String, double>? initialWeights;
  final ValueChanged<Map<String, double>?>? onWeightsChanged;

  @override
  State<_ResizableBarLayout> createState() => _ResizableBarLayoutState();
}

class _ResizableBarLayoutState extends State<_ResizableBarLayout> {
  PanelLayoutPreferences? _preferences;
  Map<String, double>? _previewWeights;
  int? _dragDivider;
  double _dragOffset = 0;
  List<double>? _dragWidths;
  List<double>? _dragMinimums;
  List<double>? _dragWeights;
  String? _reportedError;

  void _beginDrag(
    int divider,
    List<double> widths,
    List<double> minimums,
    List<double> weights,
  ) {
    _dragDivider = divider;
    _dragOffset = 0;
    _dragWidths = List.of(widths);
    _dragMinimums = List.of(minimums);
    _dragWeights = List.of(weights);
  }

  void _updateDrag(int divider, double physicalDelta, TextDirection direction) {
    if (_dragDivider != divider ||
        _dragWidths == null ||
        _dragMinimums == null ||
        _dragWeights == null) {
      return;
    }
    _dragOffset += direction == TextDirection.ltr
        ? physicalDelta
        : -physicalDelta;
    final visible = widget.children
        .where((item) => item.visible)
        .toList(growable: false);
    final update = _weightsAfterResize(
      _dragWidths!,
      _dragMinimums!,
      visible,
      _dragWeights!,
      divider,
      _dragOffset,
    );
    if (update.isEmpty) return;
    final next = <String, double>{
      ...?(_preferences == null
          ? widget.initialWeights
          : _preferences!.weightsFor(widget.surfaceKey)),
      ...?_previewWeights,
      for (final (index, item) in visible.indexed)
        if (!item.lockWidth) item.layoutKey!: _dragWeights![index],
      ...update,
    };
    setState(() => _previewWeights = next);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = WorkspaceBars.maybeOf(context)?.panelPreferences;
    if (identical(next, _preferences)) return;
    _preferences?.removeListener(_preferencesChanged);
    _preferences = next;
    _reportedError = null;
    _preferences?.addListener(_preferencesChanged);
    _reportPreferenceError();
  }

  @override
  void didUpdateWidget(covariant _ResizableBarLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.surfaceKey != widget.surfaceKey) {
      _previewWeights = null;
      _dragDivider = null;
      _dragWidths = null;
      _dragMinimums = null;
      _dragWeights = null;
    }
  }

  void _preferencesChanged() {
    if (!mounted) return;
    if (_dragDivider == null) {
      setState(() => _previewWeights = null);
    } else if (_previewWeights == null) {
      setState(() {});
    }
    _reportPreferenceError();
  }

  void _reportPreferenceError() {
    final message = _preferences?.error;
    if (message == _reportedError) return;
    _reportedError = message;
    if (message == null) return;
    final owner = _preferences;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || owner != _preferences || owner?.error != message) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(message)));
    });
  }

  @override
  void dispose() {
    _preferences?.removeListener(_preferencesChanged);
    super.dispose();
  }

  List<double> _weights(List<BarItem> children) {
    final stored =
        _previewWeights ??
        (_preferences == null
            ? widget.initialWeights
            : _preferences!.weightsFor(widget.surfaceKey));
    // An all-zero definition shares the surplus equally. Use those same
    // effective weights for drawing and resizing, including a restored pane.
    final equal = widget.children
        .where((item) => !item.lockWidth)
        .every((item) => item.bar?.weight.toNum() == 0);
    final weights = [
      for (final item in children)
        if (item.lockWidth)
          0.0
        else
          stored?[item.layoutKey] ??
              (equal ? 1.0 : item.bar?.weight.toNum().toDouble() ?? 1.0),
    ];
    return weights.any((weight) => weight > 0)
        ? weights
        : [for (final item in children) item.lockWidth ? 0.0 : 1.0];
  }

  Map<String, double> _weightsAfterResize(
    List<double> currentWidths,
    List<double> minimums,
    List<BarItem> children,
    List<double> weights,
    int divider,
    double delta,
  ) {
    final leftSurplus = math.max(
      0.0,
      currentWidths[divider] - minimums[divider],
    );
    final rightSurplus = math.max(
      0.0,
      currentWidths[divider + 1] - minimums[divider + 1],
    );
    final available = leftSurplus + rightSurplus;
    if (available <= precisionErrorTolerance) return {};
    final nextLeft = (leftSurplus + delta).clamp(0.0, available);
    final pairWeight = weights[divider] + weights[divider + 1];
    final total = pairWeight > 0 ? pairWeight : 1.0;
    final leftWeight = total * nextLeft / available;
    final keys = [
      children[divider].layoutKey!,
      children[divider + 1].layoutKey!,
    ];
    return {keys[0]: leftWeight, keys[1]: total - leftWeight};
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      assert(
        constraints.hasBoundedWidth,
        'Resizable Panels need a finite width.',
      );
      final workspace = WorkspaceBars.maybeOf(context);
      final direction = Directionality.of(context);
      final visibleItems = widget.children
          .where((item) => item.visible)
          .toList(growable: false);
      final panelBars = [
        for (final item in visibleItems)
          item.bar == null
              ? Bar(minCol: workspace?.requested.minCol ?? 2)
              : workspace?.panelBar(item.bar!) ?? item.bar!,
      ];
      final minimums = [
        for (final panelBar in panelBars)
          panelBar.minimumExtentDp.toNum().toDouble(),
      ];
      final viewportWidth = constraints.maxWidth;
      final minimumTotal = minimums.fold<double>(
        0,
        (total, width) => total + width,
      );
      final contentWidth = math.max(viewportWidth, minimumTotal);
      final freeSpace = math.max(0.0, contentWidth - minimumTotal);
      final weights = _weights(visibleItems);
      final savedWeights =
          _previewWeights ??
          (workspace?.panelPreferences == null
              ? widget.initialWeights
              : workspace!.panelPreferences!.weightsFor(widget.surfaceKey)) ??
          const <String, double>{};
      final weightTotal = weights.fold<double>(
        0,
        (total, weight) => total + weight,
      );
      final widths = [
        for (var index = 0; index < minimums.length; index++)
          minimums[index] +
              (weightTotal == 0 ? 0 : freeSpace * weights[index] / weightTotal),
      ];
      var start = 0.0;
      final boundaries = <(int, double)>[];
      for (var i = 0; i + 1 < widths.length; i++) {
        start += widths[i];
        if (!visibleItems[i].lockWidth && !visibleItems[i + 1].lockWidth) {
          boundaries.add((i, start));
        }
      }
      final widthByKey = <String, double>{
        for (final (index, item) in visibleItems.indexed)
          item.layoutKey!: widths[index],
      };
      var logicalStart = 0.0;
      final leftByKey = <String, double>{};
      for (final item in widget.children) {
        final width = widthByKey[item.layoutKey] ?? 0;
        leftByKey[item.layoutKey!] = direction == TextDirection.ltr
            ? logicalStart
            : contentWidth - logicalStart - width;
        logicalStart += width;
      }

      final surface =
          UxBindingScope.maybeOf(context)?.target ??
          UxTargetPath.build([
            JuxLocalizationScope.of(context).appKey,
            widget.surfaceKey,
          ]);
      String name(int i) => resolveName(
        context,
        visibleItems[i].textRef ??
            UxTextReference.derived(null, visibleItems[i].layoutKey!, [
              ['panel', visibleItems[i].layoutKey!],
            ]),
      );
      void resize(int divider, double delta, {bool commit = false}) {
        final update = _weightsAfterResize(
          widths,
          minimums,
          visibleItems,
          weights,
          divider,
          delta,
        );
        if (update.isEmpty) return;
        final next = <String, double>{
          ...savedWeights,
          for (final (index, item) in visibleItems.indexed)
            if (!item.lockWidth) item.layoutKey!: weights[index],
          ...update,
        };
        setState(() => _previewWeights = next);
        if (commit) {
          final controller = workspace?.panelPreferences;
          if (controller != null) {
            unawaited(controller.setWeights(widget.surfaceKey, next));
          } else {
            widget.onWeightsChanged?.call(next);
          }
        }
      }

      Future<void> persist() async {
        final preview = _previewWeights;
        final controller = workspace?.panelPreferences;
        _dragDivider = null;
        _dragWidths = null;
        _dragMinimums = null;
        _dragWeights = null;
        if (preview == null) return;
        if (controller == null) {
          widget.onWeightsChanged?.call(preview);
          if (widget.onWeightsChanged != null && mounted) {
            setState(() => _previewWeights = null);
          }
          return;
        }
        await controller.setWeights(widget.surfaceKey, preview);
        if (mounted) setState(() => _previewWeights = null);
      }

      Future<void> reset() async {
        setState(() => _previewWeights = null);
        _dragDivider = null;
        _dragWidths = null;
        _dragMinimums = null;
        _dragWeights = null;
        widget.onWeightsChanged?.call(null);
        await workspace?.panelPreferences?.resetSurface(widget.surfaceKey);
      }

      return SingleChildScrollView(
        primary: false,
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: contentWidth,
          height: constraints.hasBoundedHeight ? constraints.maxHeight : null,
          child: Stack(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final item in widget.children)
                    Visibility(
                      key: ValueKey(item.layoutKey),
                      visible: item.visible,
                      maintainState: true,
                      // A retained editor still needs usable constraints offstage.
                      child: SizedBox(
                        width: widthByKey[item.layoutKey] ?? contentWidth,
                        child: PanelPlacement(
                          left: leftByKey[item.layoutKey]!,
                          child: item.child,
                        ),
                      ),
                    ),
                ],
              ),
              for (final (index, boundary) in boundaries)
                PositionedDirectional(
                  start: boundary - 14,
                  top: 0,
                  bottom: 0,
                  child: UxResizeHandle(
                    target: surface.append([
                      'split',
                      visibleItems[index].layoutKey!,
                      visibleItems[index + 1].layoutKey!,
                    ]),
                    first: name(index),
                    second: name(index + 1),
                    position: widths[index],
                    minimum: minimums[index],
                    maximum:
                        widths[index] + widths[index + 1] - minimums[index + 1],
                    extent: contentWidth,
                    key: ValueKey('divider-${widget.surfaceKey}-$index'),
                    onStart: () => _beginDrag(index, widths, minimums, weights),
                    onDelta: (delta) => _updateDrag(index, delta, direction),
                    onCommit: persist,
                    onAdjust: (delta) => resize(index, delta, commit: true),
                    onReset: reset,
                    enabled:
                        (workspace?.panelPreferences?.isReady ?? true) &&
                        (widths[index] > minimums[index] + 0.5 ||
                            widths[index + 1] > minimums[index + 1] + 0.5),
                    canReset:
                        savedWeights.isNotEmpty || _previewWeights != null,
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// Drag deltas are physical. Adjustments are logical growth of the first pane.
class UxResizeHandle extends StatefulWidget {
  const UxResizeHandle({
    super.key,
    required this.target,
    required this.first,
    required this.second,
    required this.position,
    required this.minimum,
    required this.maximum,
    required this.extent,
    required this.onAdjust,
    required this.onReset,
    required this.onDelta,
    this.onStart,
    this.onCommit,
    this.axis = Axis.horizontal,
    this.enabled = true,
    this.canReset = true,
    this.step = 16,
  });
  final UxTargetPath target;
  final String first, second;
  final double position, minimum, maximum, extent, step;
  final Axis axis;
  final bool enabled, canReset;
  final VoidCallback? onStart, onCommit;
  final VoidCallback onReset;
  final ValueChanged<double> onDelta, onAdjust;
  @override
  State<UxResizeHandle> createState() => _ResizeState();
}

class _ResizeState extends State<UxResizeHandle> {
  final _focus = FocusNode();
  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final horizontal = w.axis == Axis.horizontal;
    final rtl = horizontal && Directionality.of(context) == TextDirection.rtl;
    final up = w.enabled && w.maximum > w.position + 0.5;
    final down = w.enabled && w.minimum < w.position - 0.5;
    final interactive = up || down || w.canReset;
    String size(double delta) =>
        '${((w.position + delta).clamp(w.minimum, math.max(w.minimum, w.maximum)) / math.max(1, w.extent) * 100).toStringAsFixed(1)}%';
    void adjust(double amount) {
      if (amount > 0 ? up : down) {
        w.onAdjust(
          amount.clamp(w.minimum - w.position, w.maximum - w.position),
        );
      }
    }

    void start(DragStartDetails details) => w.onStart?.call();
    void drag(DragUpdateDetails details) => w.onDelta(details.primaryDelta!);
    void end(DragEndDetails details) => w.onCommit?.call();
    final label = resolveSharedMessage(
      context,
      'layout.resizePanels',
      args: {'first': w.first, 'second': w.second},
    );
    return MouseRegion(
      cursor: w.enabled
          ? (horizontal
                ? SystemMouseCursors.resizeLeftRight
                : SystemMouseCursors.resizeUpDown)
          : MouseCursor.defer,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragStart: horizontal && w.enabled ? start : null,
        onHorizontalDragUpdate: horizontal && w.enabled ? drag : null,
        onHorizontalDragEnd: horizontal && w.enabled ? end : null,
        onVerticalDragStart: !horizontal && w.enabled ? start : null,
        onVerticalDragUpdate: !horizontal && w.enabled ? drag : null,
        onVerticalDragEnd: !horizontal && w.enabled ? end : null,
        onTap: interactive ? _focus.requestFocus : null,
        onDoubleTap: w.canReset ? w.onReset : null,
        child: Focus(
          focusNode: _focus,
          canRequestFocus: interactive,
          includeSemantics: false,
          onFocusChange: (_) {
            if (mounted) setState(() {});
          },
          onKeyEvent: (_, event) {
            if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
              return KeyEventResult.ignored;
            }
            final key = event.logicalKey;
            if (key == LogicalKeyboardKey.home && w.canReset) {
              w.onReset();
              return KeyEventResult.handled;
            }
            final forward = horizontal
                ? LogicalKeyboardKey.arrowRight
                : LogicalKeyboardKey.arrowDown;
            final back = horizontal
                ? LogicalKeyboardKey.arrowLeft
                : LogicalKeyboardKey.arrowUp;
            if (key != forward && key != back) return KeyEventResult.ignored;
            adjust((key == forward) != rtl ? w.step : -w.step);
            return KeyEventResult.handled;
          },
          child: Semantics(
            identifier: w.target.encoded,
            label: label,
            value: size(0),
            focusable: interactive,
            focused: _focus.hasFocus,
            increasedValue: up ? size(w.step) : null,
            decreasedValue: down ? size(-w.step) : null,
            onTap: interactive ? _focus.requestFocus : null,
            onLongPress: w.canReset ? w.onReset : null,
            onIncrease: up ? () => adjust(w.step) : null,
            onDecrease: down ? () => adjust(-w.step) : null,
            child: SizedBox(
              width: horizontal ? 28 : double.infinity,
              height: horizontal ? double.infinity : 28,
              child: Center(
                child: Container(
                  width: horizontal ? 4 : 36,
                  height: horizontal ? 36 : 4,
                  decoration: BoxDecoration(
                    color: _focus.hasFocus
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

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
