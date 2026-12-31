import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter/widgets.dart';
import 'package:jcore/data.dart' show Numeric;
import 'package:jcore/jux.dart'
    show
        Bar,
        IBar,
        PanelArrangement,
        SurfaceLayoutColumn,
        SurfaceLayoutDefinition,
        SurfaceLayoutKind,
        UxTargetPath,
        UxTextReference;
import 'package:material_ui/material_ui.dart' show Theme;

import '../localization/jux_localization_scope.dart';
import '../localization/message_resolver.dart';
import '../localization/ux_binding.dart';
import '../workspace/workspace_layout_preferences.dart';
import 'bar_layout.dart';
import 'stacked_panels.dart';

/// A Surface column's content minimum and permitted compression in whole Bars.
/// Stacked slots share this width. Their Bodies decide how to handle overflow.
class SurfaceColumnWidth {
  const SurfaceColumnWidth({
    required this.minimumBars,
    this.toleranceBars = 0,
    this.locked = false,
  }) : assert(minimumBars > 0),
       assert(toleranceBars >= 0 && toleranceBars < minimumBars),
       assert(!locked || toleranceBars == 0);

  final int minimumBars;
  final int toleranceBars;
  final bool locked;

  int get viewportBars => locked ? minimumBars : minimumBars - toleranceBars;
}

/// Total Panel height in dp, including the fixed Top Bar and Toolbar.
class SurfacePanelHeight {
  const SurfacePanelHeight({
    required this.minimum,
    this.tolerance = 0,
    this.locked = false,
  }) : assert(minimum > 0),
       assert(tolerance >= 0 && tolerance < minimum),
       assert(!locked || tolerance == 0);

  final double minimum, tolerance;
  final bool locked;
  double get floor => minimum - tolerance;
}

/// Used by the host's eligibility check and the renderer's vertical splitter.
class SurfaceStackSizing {
  const SurfaceStackSizing({
    required this.top,
    required this.bottom,
    this.allowResize = true,
  });

  /// A spanning top row takes its declared height. The taller of the two
  /// lower minima governs the remaining row, including permitted compression.
  factory SurfaceStackSizing.forTopRow(PanelArrangement layout) {
    final key = layout.geometry.topSlot!.key;
    final header = layout.heights[key];
    var minimum = 0;
    var floor = 0;
    for (final column in layout.geometry.columns) {
      final limit = layout.heights[column.slots.single.key];
      final height = limit?.minimum ?? 160;
      minimum = math.max(minimum, height);
      floor = math.max(floor, height - (limit?.tolerance ?? 0));
    }
    return SurfaceStackSizing(
      top: SurfacePanelHeight(
        minimum: header?.minimum.toDouble() ?? defaultTopHeight,
        tolerance: header?.tolerance.toDouble() ?? 0,
        locked: header?.locked ?? false,
      ),
      bottom: SurfacePanelHeight(
        minimum: minimum.toDouble(),
        tolerance: (minimum - floor).toDouble(),
      ),
      allowResize: false,
    );
  }

  static const defaultTopHeight = 180.0;

  final SurfacePanelHeight top, bottom;
  final bool allowResize;
  bool get adjustable => allowResize && !top.locked && !bottom.locked;
  double get divider => adjustable ? 28 : 0;
  double get minimumHeight => top.floor + bottom.floor + divider;

  // A compressed stack shares the deficit according to allowed tolerance.
  // Otherwise both minima are reserved before applying the user's split.
  ({double low, double high}) bounds(double available) {
    final deficit = top.minimum + bottom.minimum - available;
    if (deficit > 0) {
      final tolerance = top.tolerance + bottom.tolerance;
      final position = tolerance == 0
          ? top.minimum
          : top.minimum - deficit * top.tolerance / tolerance;
      return (low: position, high: position);
    }
    final high = available - bottom.minimum;
    if (top.locked) return (low: top.minimum, high: top.minimum);
    if (bottom.locked) return (low: high, high: high);
    return (low: top.minimum, high: math.max(top.minimum, high));
  }
}

/// Composes app-owned Panel widgets using a shared JCore Surface layout.
///
/// A layout definition owns slot geometry. The host owns the widgets, labels,
/// route state and commands assigned to those slots. [activeSlot] selects the
/// Panel shown alone when the requested arrangement does not fit. Panels that
/// leave the visible arrangement stay mounted offstage so local scroll and
/// editor state survive layout changes. Parked controls leave the focus tree
/// and become focusable again when their Panel returns.
class JuxSurfaceLayout extends StatefulWidget {
  const JuxSurfaceLayout({
    super.key,
    required this.layout,
    required this.surfaceKey,
    required this.panels,
    required this.columnIdentities,
    required this.panelIdentities,
    this.activeSlot,
    this.activePanelIdentity,
    this.onPanelActivated,
    this.allowPanelFocus = true,
    this.panelLabels = const {},
    this.panelTextReferences = const {},
    this.minimumColumns = const {},
    this.columnWidths = const {},
    this.allowColumnResize = true,
    this.stackSizing,
    this.lockedRowHeight,
    this.splitScope,
    this.majorOnLeading = true,
    this.initialCenterShare = .5,
    this.minimumStackPaneExtent = 160,
    this.centerDividerKey,
  }) : assert(surfaceKey != ''),
       assert(initialCenterShare > 0 && initialCenterShare < 1),
       assert(minimumStackPaneExtent > 0);

  final SurfaceLayoutKind layout;
  final String surfaceKey;
  final Map<String, Widget> panels;

  /// The currently selected Panel, used when the full arrangement cannot fit.
  /// The layout's first slot is selected when this is omitted or unavailable.
  final String? activeSlot;

  /// Logical identity of the active Panel.
  final String? activePanelIdentity;

  /// Called when focus enters a Panel or the user presses inside it.
  final ValueChanged<String>? onPanelActivated;

  /// Hosts with retained, inactive Surfaces can disable their focus scopes.
  final bool allowPanelFocus;

  final Map<String, String> panelLabels;

  /// Optional localized names used by dividers and accessibility semantics.
  final Map<String, UxTextReference> panelTextReferences;

  /// Optional larger minimum widths, keyed by Panel slot.
  final Map<String, int> minimumColumns;

  /// Optional width rules by geometry column key. Catalog, Workspace and
  /// [minimumColumns] limits remain hard floors. Equal grids share one rule.
  final Map<String, SurfaceColumnWidth> columnWidths;

  /// The host may keep automatic growth while disabling manual adjustments.
  final bool allowColumnResize;
  final SurfaceStackSizing? stackSizing;

  /// A shared extent for every cell in an equal-row stack or grid.
  final double? lockedRowHeight;

  /// Optional split preference scope independent of retained Panel identity.
  final String? splitScope;

  /// Stable semantic identities for horizontal splitters, keyed by geometry
  /// column. Hosts can keep accessibility IDs independent of slot placement.
  final Map<String, String> columnIdentities;

  /// Stable Panel identities, keyed by geometry slot.
  ///
  /// MJUX uses these identities to retain Panel subtrees when a host moves the
  /// same logical Panel to another slot, and for stacked splitter targets.
  final Map<String, String> panelIdentities;

  /// Places the major Panel at the leading edge for the major/minor layout.
  final bool majorOnLeading;
  final double initialCenterShare;

  /// Smallest usable height for each Panel in a vertical stack.
  final double minimumStackPaneExtent;
  final Key? centerDividerKey;

  @override
  State<JuxSurfaceLayout> createState() => _JuxSurfaceLayoutState();
}

class _JuxSurfaceLayoutState extends State<JuxSurfaceLayout> {
  static const double _interPanelOutlineWidth = 1;
  static const _interPanelOutlineKey = 'surface-layout-panel-outline';
  final Map<String, GlobalKey> _panelKeys = {};
  final Map<String, Map<String, double>> _localWeights = {};

  GlobalKey _keyFor(String slot) {
    final identity = _panelIdentity(slot);
    return _panelKeys.putIfAbsent(
      identity,
      () => GlobalKey(debugLabel: 'jux-surface-${widget.surfaceKey}-$identity'),
    );
  }

  Widget _panel(String slot, {bool parked = false}) {
    final identity = _panelIdentity(slot);
    // The outline belongs to the layout. Keep it outside the keyed subtree
    // so moving to a single Panel preserves the editor and its focus node.
    final panel = _RetainedSurfacePanel(
      key: _keyFor(slot),
      identity: identity,
      active: identity == widget.activePanelIdentity,
      allowFocus: widget.allowPanelFocus,
      parked: parked,
      onActivated: widget.allowPanelFocus ? widget.onPanelActivated : null,
      child: widget.panels[slot]!,
    );
    if (parked || widget.layout == SurfaceLayoutKind.single) return panel;
    return DecoratedBox(
      key: ValueKey('$_interPanelOutlineKey-${_panelIdentity(slot)}'),
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
          width: _interPanelOutlineWidth,
        ),
      ),
      child: panel,
    );
  }

  @override
  void didUpdateWidget(covariant JuxSurfaceLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.surfaceKey != widget.surfaceKey) {
      _panelKeys.clear();
      _localWeights.clear();
    }
  }

  void _rememberWeights(String key, Map<String, double>? weights) {
    setState(() {
      if (weights == null) {
        _localWeights.remove(key);
      } else {
        _localWeights[key] = Map.of(weights);
      }
    });
  }

  String _panelIdentity(String slot) {
    final identity = widget.panelIdentities[slot];
    if (identity == null || identity.trim().isEmpty) {
      throw ArgumentError.value(
        slot,
        'panelIdentities',
        'Missing logical Panel identity',
      );
    }
    return identity;
  }

  String _columnIdentity(SurfaceLayoutColumn column) {
    final identity = widget.columnIdentities[column.key];
    if (identity == null || identity.trim().isEmpty) {
      throw ArgumentError.value(
        column.key,
        'columnIdentities',
        'Missing logical column identity',
      );
    }
    return identity;
  }

  void _validateIdentities(SurfaceLayoutDefinition definition) {
    if (!definition.slotKeys.every(widget.panels.containsKey)) {
      throw ArgumentError.value(
        widget.panels.keys,
        'panels',
        'Provide a Panel widget for every slot in the selected layout.',
      );
    }

    final panelIdentities = <String>{};
    for (final slot in widget.panels.keys) {
      final identity = _panelIdentity(slot);
      if (!panelIdentities.add(identity)) {
        throw ArgumentError.value(
          identity,
          'panelIdentities',
          'Logical Panel identities must be unique.',
        );
      }
    }

    final columnIdentities = <String>{};
    for (final column in definition.columns) {
      final identity = _columnIdentity(column);
      if (!columnIdentities.add(identity)) {
        throw ArgumentError.value(
          identity,
          'columnIdentities',
          'Logical column identities must be unique.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final definition = SurfaceLayoutDefinition.forKind(widget.layout);
    _validateIdentities(definition);
    assert(
      widget.panels.keys.every(
        (slot) => widget.panelIdentities[slot]?.trim().isNotEmpty == true,
      ),
      'Provide a logical identity for every Panel widget.',
    );
    assert(
      definition.columns.every(
        (column) =>
            widget.columnIdentities[column.key]?.trim().isNotEmpty == true,
      ),
      'Provide a logical identity for every resizable column.',
    );
    assert(
      definition.slotKeys.every(widget.panels.containsKey),
      'Provide one Panel widget for every slot in the Surface layout.',
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            widget.layout == SurfaceLayoutKind.dualMajorMinor &&
                !widget.majorOnLeading
            ? definition.columns.reversed.toList(growable: false)
            : definition.columns;
        final workspace = WorkspaceBars.maybeOf(context);
        final sharedWidth = definition.sharedColumnWidth;
        if (sharedWidth && widget.columnWidths.length > 1) {
          throw ArgumentError.value(
            widget.columnWidths,
            'columnWidths',
            'Equal columns require a single shared width rule.',
          );
        }
        final equalWidth = sharedWidth
            ? widget.columnWidths.values.firstOrNull
            : null;
        final widths = [
          for (final column in columns)
            _columnWidth(
              column,
              workspace,
              equalWidth ?? widget.columnWidths[column.key],
            ),
        ];
        final minimum = widths.fold<double>(
          0,
          (sum, w) => sum + w.floor * w.span.toNum(),
        );
        final preferred = widths.fold<double>(
          0,
          (sum, w) => sum + w.minimum * w.span.toNum(),
        );
        final top = definition.topSlot;
        final topSizing = top == null
            ? null
            : widget.stackSizing ??
                  SurfaceStackSizing(
                    top: const SurfacePanelHeight(
                      minimum: SurfaceStackSizing.defaultTopHeight,
                    ),
                    bottom: SurfacePanelHeight(
                      minimum: widget.minimumStackPaneExtent,
                    ),
                    allowResize: false,
                  );
        final topWidth = top == null
            ? 0.0
            : (widget.minimumColumns[top.key] ?? 0) *
                  widths.first.span.toNum().toDouble();
        final compactWidth =
            widget.layout != SurfaceLayoutKind.single &&
            constraints.maxWidth < math.max(minimum, topWidth);
        final compactHeight =
            definition.fixedEqualRows &&
            constraints.maxHeight <
                2 * (widget.lockedRowHeight ?? widget.minimumStackPaneExtent);
        final showActiveOnly =
            compactWidth ||
            compactHeight ||
            (topSizing != null &&
                constraints.maxHeight <
                    topSizing.top.floor + topSizing.bottom.floor);
        final activeSlot = _resolvedActiveSlot(definition);
        final visibleSlots = showActiveOnly
            ? <String>{activeSlot}
            : definition.slotKeys.toSet();

        Widget arrangement;
        if (showActiveOnly) {
          arrangement = SizedBox.expand(child: _panel(activeSlot));
        } else if (widget.layout == SurfaceLayoutKind.single) {
          arrangement = widths.single.locked
              ? Align(
                  alignment: AlignmentDirectional.topStart,
                  child: SizedBox(
                    width: minimum,
                    height: double.infinity,
                    child: _panel('primary'),
                  ),
                )
              : SizedBox.expand(child: _panel('primary'));
        } else {
          // While the Surface is short of the content minimums, distribute
          // only the permitted tolerance. Saved splits resume above them.
          final compressed = constraints.maxWidth < preferred;
          final columnKey =
              '${widget.splitScope ?? widget.surfaceKey}-${widget.layout.name}-columns';
          arrangement = BarLayout(
            key: ValueKey(columnKey),
            surfaceKey: columnKey,
            resizable:
                widget.allowColumnResize &&
                !sharedWidth &&
                !compressed &&
                widths.where((w) => !w.locked).length >= 2,
            initialWeights: _localWeights[columnKey],
            onWeightsChanged: (weights) => _rememberWeights(columnKey, weights),
            children: [
              for (final (index, column) in columns.indexed)
                BarItem(
                  layoutKey: _columnIdentity(column),
                  textRef: _textReference(column.slots.first.key),
                  lockWidth: widths[index].locked,
                  bar: widths[index].bar(compressed),
                  child: _columnContent(context, column, activeSlot),
                ),
            ],
          );
          if (top != null && topSizing != null) {
            arrangement = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: topSizing.bounds(constraints.maxHeight).low,
                  child: StackedPanelScope(child: _panel(top.key)),
                ),
                Expanded(child: arrangement),
              ],
            );
          }
        }

        final parkedSlots = widget.panels.keys
            .where((slot) => !visibleSlots.contains(slot))
            .toList(growable: false);
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(child: arrangement),
            for (final slot in parkedSlots) _panel(slot, parked: true),
          ],
        );
      },
    );
  }

  String _resolvedActiveSlot(SurfaceLayoutDefinition definition) {
    final requested = widget.activeSlot;
    if (requested != null && definition.slotKeys.contains(requested)) {
      return requested;
    }
    if (widget.layout == SurfaceLayoutKind.dualMajorMinor) {
      return 'major';
    }
    return definition.slotKeys.first;
  }

  _ColumnWidth _columnWidth(
    SurfaceLayoutColumn column,
    WorkspaceBars? workspace,
    SurfaceColumnWidth? rule,
  ) {
    // The widest lower cell sets the minimum for shared-width columns.
    final geometry = SurfaceLayoutDefinition.forKind(widget.layout);
    final slots = geometry.sharedColumnWidth
        ? geometry.columns.expand((c) => c.slots)
        : column.slots;
    final requestedMinimum = slots.fold<int>(column.minCol, (minimum, slot) {
      final configured = widget.minimumColumns[slot.key];
      return configured == null || configured < minimum ? minimum : configured;
    });
    final request = Bar(minCol: requestedMinimum);
    final base = workspace?.panelBar(request) ?? request;
    final locked = rule?.locked ?? column.weight == 0;
    return _ColumnWidth(
      span: base.span,
      floor: math.max(base.minCol, rule?.viewportBars ?? 0),
      minimum: math.max(base.minCol, rule?.minimumBars ?? 0),
      weight: locked ? 0 : math.max(1, column.weight),
    );
  }

  Widget _columnContent(
    BuildContext context,
    SurfaceLayoutColumn column,
    String activeSlot,
  ) {
    if (column.slots.length == 1) return _panel(column.slots.single.key);
    if (SurfaceLayoutDefinition.forKind(widget.layout).fixedEqualRows) {
      final top = column.slots.first.key;
      final bottom = column.slots.last.key;
      return StackedPanels(
        key: ValueKey((_panelIdentity(top), _panelIdentity(bottom))),
        top: _panel(top),
        bottom: _panel(bottom),
        topHeight: widget.lockedRowHeight,
        bottomHeight: widget.lockedRowHeight,
      );
    }
    assert(
      column.slots.length == 2,
      'Surface columns support two stacked Panels.',
    );
    final target =
        UxBindingScope.maybeOf(context)?.target ??
        UxTargetPath.build([
          JuxLocalizationScope.of(context).appKey,
          'surface',
          widget.surfaceKey,
        ]);
    final topKey = column.slots[0].key;
    final bottomKey = column.slots[1].key;
    String labelFor(String key) => resolveName(context, _textReference(key));
    final stackActiveSlot = activeSlot == topKey || activeSlot == bottomKey
        ? activeSlot
        : topKey;
    final stackKey =
        '${widget.splitScope ?? widget.surfaceKey}-${widget.layout.name}-stack';
    return _VerticalSurfaceStack(
      key: ValueKey(stackKey),
      dividerKey: widget.centerDividerKey,
      preferenceKey: stackKey,
      initialWeights: _localWeights[stackKey],
      onWeightsChanged: (weights) => _rememberWeights(stackKey, weights),
      target: target,
      topKey: topKey,
      bottomKey: bottomKey,
      topIdentity: _panelIdentity(topKey),
      bottomIdentity: _panelIdentity(bottomKey),
      activeSlot: stackActiveSlot,
      topLabel: labelFor(topKey),
      bottomLabel: labelFor(bottomKey),
      topFlex: column.slots[0].flex,
      bottomFlex: column.slots[1].flex,
      initialTopShare: widget.initialCenterShare,
      sizing:
          widget.stackSizing ??
          SurfaceStackSizing(
            top: SurfacePanelHeight(minimum: widget.minimumStackPaneExtent),
            bottom: SurfacePanelHeight(minimum: widget.minimumStackPaneExtent),
          ),
      top: _panel(topKey),
      bottom: _panel(bottomKey),
      parkedTop: _panel(topKey, parked: true),
      parkedBottom: _panel(bottomKey, parked: true),
    );
  }

  UxTextReference _textReference(String key) =>
      widget.panelTextReferences[key] ??
      UxTextReference.single('surfaceLayout.slot.$key', _label(key));

  String _label(String key) => widget.panelLabels[key] ?? key;
}

class _ColumnWidth {
  const _ColumnWidth({
    required this.span,
    required this.floor,
    required this.minimum,
    required this.weight,
  });

  final Numeric span;
  final int floor, minimum, weight;
  bool get locked => weight == 0;

  IBar bar(bool compressed) => Bar(
    span: span,
    minCol: compressed ? floor : minimum,
    weight: Numeric.from(compressed ? minimum - floor : weight),
  );
}

class _RetainedSurfacePanel extends StatefulWidget {
  const _RetainedSurfacePanel({
    super.key,
    required this.identity,
    required this.active,
    required this.allowFocus,
    required this.parked,
    required this.onActivated,
    required this.child,
  });

  final String identity;
  final bool active;
  final bool allowFocus;
  final bool parked;
  final ValueChanged<String>? onActivated;
  final Widget child;

  @override
  State<_RetainedSurfacePanel> createState() => _RetainedSurfacePanelState();
}

class _RetainedSurfacePanelState extends State<_RetainedSurfacePanel> {
  BoxConstraints? _visibleConstraints;
  late FocusNode _group;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode(debugLabel: 'surface-panel-${widget.identity}');
    if (widget.active && widget.allowFocus && !widget.parked) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            widget.active &&
            widget.allowFocus &&
            !widget.parked &&
            !_focusNode.hasFocus) {
          _focusNode.requestFocus();
        }
      });
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  void activate() {
    super.activate();
    // A GlobalKey move detaches the Panel before inserting it under the new
    // layout. A parked branch skips the next semantics walk, so cached geometry
    // can still point at the old row. Invalidate it only on the detached root.
    final root = context.findRenderObject();
    if (root != null && root.parent == null && !root.attached) {
      root.clearSemantics();
    }
  }

  @override
  void didUpdateWidget(covariant _RetainedSurfacePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Release the old focus chain before reparenting a focused editor.
    if ((!oldWidget.parked && widget.parked) ||
        (oldWidget.allowFocus && !widget.allowFocus)) {
      _focusNode.unfocus();
      _group.unfocus();
    }
    if ((!oldWidget.active || !oldWidget.allowFocus) &&
        widget.active &&
        widget.allowFocus &&
        !widget.parked) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            widget.active &&
            widget.allowFocus &&
            !widget.parked &&
            !_focusNode.hasFocus) {
          _focusNode.requestFocus();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: widget.parked || !widget.allowFocus
        ? null
        : (_) {
            widget.onActivated?.call(widget.identity);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted &&
                  widget.allowFocus &&
                  !widget.parked &&
                  !_focusNode.hasFocus) {
                _focusNode.requestFocus();
              }
            });
          },
    child: Focus(
      focusNode: _focusNode,
      canRequestFocus: !widget.parked && widget.allowFocus,
      skipTraversal: true,
      onFocusChange: (focused) {
        if (focused && !widget.parked && widget.allowFocus) {
          widget.onActivated?.call(widget.identity);
        }
      },
      child: FocusTraversalGroup(
        // Group each Panel in reading order without introducing a closed Tab loop.
        onFocusNodeCreated: (node) => _group = node,
        descendantsAreFocusable: !widget.parked,
        descendantsAreTraversable: !widget.parked,
        child: Offstage(
          offstage: widget.parked,
          child: LayoutBuilder(
            builder: (context, constraints) {
              // The parent Surface need not rebuild when only its bounds change.
              // Keep the last visible viewport with the logical Panel itself.
              if (!widget.parked) _visibleConstraints = constraints;
              final viewport = _visibleConstraints ?? constraints;
              return OverflowBox(
                fit: OverflowBoxFit.deferToChild,
                alignment: Alignment.topLeft,
                minWidth: viewport.minWidth,
                maxWidth: viewport.maxWidth,
                minHeight: viewport.minHeight,
                maxHeight: viewport.maxHeight,
                child: widget.child,
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _VerticalSurfaceStack extends StatefulWidget {
  const _VerticalSurfaceStack({
    super.key,
    this.dividerKey,
    required this.preferenceKey,
    required this.target,
    required this.topKey,
    required this.bottomKey,
    required this.topIdentity,
    required this.bottomIdentity,
    required this.activeSlot,
    required this.topLabel,
    required this.bottomLabel,
    required this.topFlex,
    required this.bottomFlex,
    required this.initialTopShare,
    required this.sizing,
    required this.top,
    required this.bottom,
    required this.parkedTop,
    required this.parkedBottom,
    required this.initialWeights,
    required this.onWeightsChanged,
  });

  final String preferenceKey;
  final Key? dividerKey;
  final UxTargetPath target;
  final String topKey, bottomKey, topIdentity, bottomIdentity, activeSlot;
  final String topLabel, bottomLabel;
  final int topFlex, bottomFlex;
  final double initialTopShare;
  final SurfaceStackSizing sizing;
  final Widget top, bottom, parkedTop, parkedBottom;
  final Map<String, double>? initialWeights;
  final ValueChanged<Map<String, double>?> onWeightsChanged;

  @override
  State<_VerticalSurfaceStack> createState() => _VerticalSurfaceStackState();
}

class _VerticalSurfaceStackState extends State<_VerticalSurfaceStack> {
  PanelLayoutPreferences? _preferences;
  Map<String, double>? _previewWeights;
  bool _ready = true;
  bool _dragging = false;
  bool _preferencesChangedDuringDrag = false;
  double _dragOffset = 0;
  Map<String, double>? _observedWeights;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = WorkspaceBars.maybeOf(context)?.panelPreferences;
    if (identical(next, _preferences)) return;
    _preferences?.removeListener(_preferencesChanged);
    _preferences = next;
    _ready = next?.isReady ?? true;
    _observedWeights = next?.weightsFor(widget.preferenceKey);
    _previewWeights = null;
    _dragging = false;
    _preferencesChangedDuringDrag = false;
    _preferences?.addListener(_preferencesChanged);
  }

  @override
  void didUpdateWidget(covariant _VerticalSurfaceStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preferenceKey != widget.preferenceKey) {
      _previewWeights = null;
      _observedWeights = _preferences?.weightsFor(widget.preferenceKey);
    }
  }

  void _preferencesChanged() {
    if (!mounted) return;
    final current = _preferences?.weightsFor(widget.preferenceKey);
    final ready = _preferences?.isReady ?? true;
    if (_ready == ready && mapEquals(current, _observedWeights)) return;
    _ready = ready;
    _observedWeights = current;
    if (_dragging) {
      _preferencesChangedDuringDrag = true;
      return;
    }
    setState(() => _previewWeights = null);
  }

  Map<String, double> _weights() {
    final weights =
        _previewWeights ??
        (_preferences == null
            ? widget.initialWeights
            : _preferences!.weightsFor(widget.preferenceKey));
    return {
      widget.topKey:
          weights?[widget.topKey] ??
          widget.topFlex.toDouble() * widget.initialTopShare,
      widget.bottomKey:
          weights?[widget.bottomKey] ??
          widget.bottomFlex.toDouble() * (1 - widget.initialTopShare),
    };
  }

  Map<String, double> _weightsAtPosition(double position, double available) {
    final range = widget.sizing.bounds(available);
    final shownPosition = position.clamp(range.low, range.high);
    final share = available <= 0 ? .5 : shownPosition / available;
    return {widget.topKey: share, widget.bottomKey: 1 - share};
  }

  void _dragBy(double delta, double available, double position) {
    if (available <= 0) return;
    _dragOffset += delta;
    setState(() {
      _previewWeights = _weightsAtPosition(position + _dragOffset, available);
    });
  }

  void _adjust(double delta, double available, double position) {
    if (available <= 0) return;
    _store(_weightsAtPosition(position + delta, available));
  }

  void _store(Map<String, double> values) {
    if (!_ready) return;
    final preferences = _preferences;
    setState(() => _previewWeights = null);
    if (preferences == null) {
      widget.onWeightsChanged(values);
    } else {
      unawaited(preferences.setWeights(widget.preferenceKey, values));
    }
  }

  void _beginDrag() {
    _dragging = true;
    _preferencesChangedDuringDrag = false;
    _dragOffset = 0;
  }

  void _commit() {
    final values = _previewWeights;
    _dragging = false;
    _dragOffset = 0;
    if (_preferencesChangedDuringDrag) {
      _preferencesChangedDuringDrag = false;
      setState(() => _previewWeights = null);
      return;
    }
    if (values != null) _store(values);
  }

  void _reset() {
    if (!_ready) return;
    _dragOffset = 0;
    setState(() => _previewWeights = null);
    final preferences = _preferences;
    if (preferences == null) {
      widget.onWeightsChanged(null);
    } else {
      unawaited(preferences.resetSurface(widget.preferenceKey));
    }
  }

  @override
  void dispose() {
    _preferences?.removeListener(_preferencesChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      assert(
        constraints.hasBoundedHeight,
        'A stacked Surface needs bounded height.',
      );
      final height = constraints.maxHeight;
      final sizing = widget.sizing;
      final available = height - sizing.divider;
      if (height < sizing.minimumHeight) {
        return Stack(
          fit: StackFit.expand,
          children: [
            if (widget.activeSlot == widget.topKey)
              Positioned.fill(child: widget.top)
            else
              widget.parkedTop,
            if (widget.activeSlot == widget.bottomKey)
              Positioned.fill(child: widget.bottom)
            else
              widget.parkedBottom,
          ],
        );
      }

      final weights = _weights();
      final total = weights[widget.topKey]! + weights[widget.bottomKey]!;
      final share = !sizing.adjustable || total <= 0
          ? widget.initialTopShare
          : weights[widget.topKey]! / total;
      final range = sizing.bounds(available);
      final position = (available * share)
          .clamp(range.low, range.high)
          .toDouble();
      if (_dragging) _dragOffset = 0;
      return StackedPanels(
        key: ValueKey((widget.topIdentity, widget.bottomIdentity)),
        top: widget.top,
        bottom: widget.bottom,
        topHeight: position,
        bottomHeight: sizing.bottom.locked
            ? sizing.bottom.minimum
            : math.max(0, available - position),
        divider: sizing.adjustable
            ? UxResizeHandle(
                key:
                    widget.dividerKey ??
                    ValueKey('surface-layout-divider-${widget.preferenceKey}'),
                target: widget.target.append([
                  'split',
                  widget.topIdentity,
                  widget.bottomIdentity,
                ]),
                first: widget.topLabel,
                second: widget.bottomLabel,
                position: position,
                minimum: range.low,
                maximum: range.high,
                extent: available,
                axis: Axis.vertical,
                // A compressed stack has no room to move. A drag here must
                // not overwrite the preferred split for a taller window.
                enabled: _ready && range.high > range.low,
                canReset: _ready,
                step: 16,
                onStart: _beginDrag,
                onDelta: (delta) => _dragBy(delta, available, position),
                onCommit: _commit,
                onAdjust: (delta) => _adjust(delta, available, position),
                onReset: _reset,
              )
            : null,
      );
    },
  );
}
