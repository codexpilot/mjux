/// Panel Toolbar component for MJUX native workspace pattern.
///
/// Configurable height command row with Back button and action commands.
/// Each command fits in one continuous section of the row.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:jcore/jux.dart' as jux;

import '../localization/message_resolver.dart';
import '../localization/ux_binding.dart';
import '../workspace/dock_geometry.dart';

/// Panel Toolbar - configurable height command row.
///
/// Contains:
/// - Back button (optional, when showBack=true, leading position)
/// - Command buttons (right-aligned, FilledButton style)
/// - Overflow menu when the commands do not fit
///
/// Uses the full pane width when there are no obstacles.
class PanelToolbar extends StatelessWidget {
  /// Creates a Panel Toolbar.
  const PanelToolbar({
    super.key,
    this.panelKey,
    required this.commands,
    this.height = 50.0,
    this.sections,
    this.showBack = false,
    this.onBack,
    this.onCommand,
    this.isEnabled,
    this.collectionView,
    this.resolution,
    this.currentPreference,
    this.onViewPreferenceChanged,
  });

  /// Command definitions from PanelDef.
  final List<jux.CommandDef> commands;
  final String? panelKey;
  String _mode(BuildContext context, int mode) {
    final base = jux.CollectionViewMode.name(mode);
    return resolveSharedMessage(
      context,
      'collection.${base.toLowerCase()}',
      fallback: base,
    );
  }

  String _auto(BuildContext context, int mode) => resolveSharedMessage(
    context,
    'collection.auto',
    fallback: 'Auto ({mode})',
    args: {'mode': _mode(context, mode)},
  );

  /// Height of the toolbar in dp.
  ///
  /// Defaults to 50.0 for backward compatibility.
  final double height;

  /// Usable intervals in panel coordinates, in physical left-to-right order.
  final List<Rect>? sections;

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

  /// Collection view definition for adaptive view selector.
  final jux.CollectionView? collectionView;

  /// Current layout resolution for view selector display.
  final jux.CollectionLayoutResolution? resolution;

  /// Current view preference ('auto' or mode code).
  final Object? currentPreference;

  /// Called when user changes view preference.
  final void Function(Object preference)? onViewPreferenceChanged;

  /// Maximum commands before showing overflow menu.
  static const int maxVisibleCommands = 4;

  bool get _shouldShowViewSelector =>
      collectionView != null &&
      resolution != null &&
      collectionView!.modes.length > 1 &&
      onViewPreferenceChanged != null;

  Widget _buildViewSelector(BuildContext context, double availableWidth) {
    final cv = collectionView!;
    final res = resolution!;
    final preference = currentPreference ?? cv.defaultMode;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final useIconsOnly = availableWidth < 480 * scale;

    String getModeLabel(int mode) => _mode(context, mode);

    IconData getModeIcon(int mode) {
      return switch (mode) {
        1 => Icons.view_list,
        2 => Icons.grid_view,
        3 => Icons.table_chart,
        _ => Icons.view_list,
      };
    }

    if (availableWidth < (cv.modes.length + 1) * 64.0) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: PopupMenuButton<Object>(
          key: const ValueKey('collection.mode'),
          tooltip: resolveSharedMessage(
            context,
            'collection.view',
            fallback: 'Collection view',
          ),
          icon: Icon(
            preference == 'auto' ? Icons.auto_mode : getModeIcon(res.mode),
          ),
          onSelected: onViewPreferenceChanged,
          itemBuilder: (_) => [
            for (final mode in <Object>['auto', ...cv.modes])
              CheckedPopupMenuItem<Object>(
                value: mode,
                checked: preference == mode,
                child: Text(
                  mode == 'auto'
                      ? _auto(context, res.mode)
                      : getModeLabel(mode as int),
                ),
              ),
          ],
        ),
      );
    }
    final segments = <ButtonSegment<Object>>[];

    // Auto segment showing current resolved mode
    segments.add(
      ButtonSegment<Object>(
        value: 'auto',
        icon: const Icon(Icons.auto_mode, size: 18),
        label: useIconsOnly ? null : Text(_auto(context, res.mode)),
        tooltip: _auto(context, res.mode),
      ),
    );

    // Individual mode segments
    for (final mode in cv.modes) {
      segments.add(
        ButtonSegment<Object>(
          value: mode,
          icon: Icon(getModeIcon(mode), size: 18),
          label: useIconsOnly ? null : Text(getModeLabel(mode)),
          tooltip: getModeLabel(mode),
        ),
      );
    }

    return SegmentedButton<Object>(
      segments: segments,
      selected: {preference},
      onSelectionChanged: (selected) {
        if (selected.isNotEmpty) {
          onViewPreferenceChanged?.call(selected.first);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final scaler = MediaQuery.textScalerOf(context);
    final back = showBack && onBack != null;
    final target = math.min(height, minimumWorkspaceTarget(theme.platform));
    final parent = UxBindingScope.maybeOf(context)?.target;
    final refs = [
      for (final c in commands)
        panelKey != null
            ? c.textReference(panelKey: panelKey!)
            : jux.UxTextReference.derived(c.textKey, c.label, [
                ['command', c.command],
              ]),
    ];
    final labels = [for (final ref in refs) resolveText(context, ref)];
    jux.UxTargetPath? path(int i) =>
        parent?.append(['command', commands[i].command]);
    bool allowed(String code) =>
        onCommand != null && (isEnabled?.call(code) ?? true);
    void dispatch(String code) {
      if (context.mounted && allowed(code)) onCommand!(code);
    }

    VoidCallback? callback(int i) => allowed(commands[i].command)
        ? () => dispatch(commands[i].command)
        : null;
    final widths = [
      for (final label in labels)
        math.max(
          64.0,
          TextPainter.computeWidth(
                text: TextSpan(
                  text: label.name,
                  style: theme.textTheme.labelLarge,
                ),
                textScaler: scaler,
                textDirection: Directionality.of(context),
              ).ceilToDouble() +
              48,
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final gaps =
            sections ?? [Rect.fromLTWH(0, 0, constraints.maxWidth, height)];
        if (gaps.isEmpty) return SizedBox(height: height);
        final lanes = rtl ? gaps.reversed.toList() : gaps;
        // Allocate full targets before spending spare space on margins.
        final margin = List.filled(lanes.length, 0.0);
        final placed = [for (final _ in lanes) <int>[]];
        final visible = <int>[];
        final hidden = <int>[];
        var menuBack = false;
        var menuView = false;

        // Pack in reading order from the trailing edge. Reserve the overflow
        // target before allocating command buttons, never across a blocked gap.
        bool allocate() {
          final free = [for (final lane in lanes) lane.width];
          if (back && !menuBack) free.first -= target;
          if (_shouldShowViewSelector && !menuView) free.first -= target;
          if (hidden.isNotEmpty || menuBack || menuView) free.last -= target;
          if (free.any((width) => width < 0)) return false;
          for (final lane in placed) {
            lane.clear();
          }
          var lane = lanes.length - 1;
          for (final index in visible.reversed) {
            final width = widths[index] + 8;
            while (lane >= 0 && free[lane] < width) {
              lane--;
            }
            if (lane < 0) return false;
            free[lane] -= width;
            placed[lane].insert(0, index);
          }
          for (final (i, remaining) in free.indexed) {
            margin[i] = math.min(16.0, remaining / 2);
          }
          return true;
        }

        // Prefer Back and Save when only some commands fit. Keep the original
        // order of both the visible controls and the overflow entries.
        final priority = [
          for (final (i, c) in commands.indexed)
            if (c.command == 'back' || c.command == 'save') i,
          for (final (i, c) in commands.indexed)
            if (c.command != 'back' && c.command != 'save') i,
        ];
        final limit = commands.length > maxVisibleCommands
            ? maxVisibleCommands - 1
            : commands.length;
        for (var count = limit; count >= 0; count--) {
          visible
            ..clear()
            ..addAll(priority.take(count))
            ..sort();
          hidden
            ..clear()
            ..addAll(priority.skip(count))
            ..sort();
          if (allocate()) break;
          if (count == 0) {
            menuBack = back;
            menuView = _shouldShowViewSelector;
            allocate();
          }
        }

        Widget row(int i) => Padding(
          padding: EdgeInsets.symmetric(horizontal: margin[i]),
          child: Row(
            children: [
              if (i == 0 && back && !menuBack)
                IconButton(
                  icon: const Icon(Icons.arrow_back),
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  style: IconButton.styleFrom(
                    minimumSize: Size.square(target),
                    fixedSize: Size.square(target),
                    visualDensity: VisualDensity.standard,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: onBack,
                ),
              if (i == 0 && _shouldShowViewSelector && !menuView)
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) =>
                        _buildViewSelector(context, box.maxWidth),
                  ),
                )
              else
                const Spacer(),
              for (final index in placed[i]) ...[
                UxAction(
                  target: path(index),
                  text: labels[index],
                  onTap: callback(index),
                  child: Tooltip(
                    message: labels[index].tooltip ?? '',
                    excludeFromSemantics: true,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: Size(64, target),
                        visualDensity: VisualDensity.standard,
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                      ),
                      onPressed: callback(index),
                      child: Text(
                        labels[index].name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (i == lanes.length - 1 &&
                  (hidden.isNotEmpty || menuBack || menuView))
                SizedBox.square(
                  dimension: target,
                  child: PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert),
                    tooltip: resolveSharedMessage(
                      context,
                      'command.more',
                      fallback: 'More commands',
                    ),
                    onSelected: (code) {
                      if (menuView && code.startsWith('view.')) {
                        final mode = code.substring(5);
                        onViewPreferenceChanged?.call(
                          int.tryParse(mode) ?? mode,
                        );
                      } else if (menuBack && code == 'back') {
                        onBack?.call();
                      } else {
                        dispatch(code);
                      }
                    },
                    itemBuilder: (_) => [
                      if (menuBack)
                        PopupMenuItem(
                          value: 'back',
                          child: Text(
                            MaterialLocalizations.of(context).backButtonTooltip,
                          ),
                        ),
                      if (menuView)
                        for (final mode in <Object>[
                          'auto',
                          ...collectionView!.modes,
                        ])
                          CheckedPopupMenuItem<String>(
                            value: 'view.$mode',
                            checked:
                                mode ==
                                (currentPreference ??
                                    collectionView!.defaultMode),
                            child: Text(
                              mode == 'auto'
                                  ? _auto(context, resolution!.mode)
                                  : _mode(context, mode as int),
                            ),
                          ),
                      for (final index in hidden)
                        _CommandItem(
                          value: commands[index].command,
                          enabled: callback(index) != null,
                          target: path(index),
                          reference: refs[index],
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
        return Container(
          height: height,
          color: theme.colorScheme.surface,
          foregroundDecoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
          ),
          child: sections == null
              ? row(0)
              : Stack(
                  children: [
                    for (final (i, lane) in lanes.indexed)
                      Positioned(
                        left: lane.left,
                        width: lane.width,
                        top: 0,
                        bottom: 0,
                        child: row(i),
                      ),
                  ],
                ),
        );
      },
    );
  }
}

/// The route owns its context and can outlive a catalog revision.
class _CommandItem extends PopupMenuItem<String> {
  const _CommandItem({
    required super.value,
    required super.enabled,
    required this.target,
    required this.reference,
  }) : super(child: null);
  final jux.UxTargetPath? target;
  final jux.UxTextReference reference;
  @override
  PopupMenuItemState<String, _CommandItem> createState() => _CommandItemState();
}

class _CommandItemState extends PopupMenuItemState<String, _CommandItem> {
  @override
  Widget buildChild() => Text(resolveName(context, widget.reference));
  @override
  Widget build(BuildContext context) => UxAction(
    target: widget.target,
    text: resolveText(context, widget.reference),
    onTap: widget.enabled ? handleTap : null,
    child: super.build(context),
  );
}
