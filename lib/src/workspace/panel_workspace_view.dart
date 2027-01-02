import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:jcore/jux.dart';
import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, LogicalKeyboardKey;

import '../control/change_password.dart';
import '../layout/bar_layout.dart';
import '../layout/surface_panel_layout.dart';
import '../localization/message_resolver.dart';
import '../panel/record_data_panel.dart';
import '../renderer/panel_renderer.dart';
import '../renderer/renderer.dart';
import 'adaptive_workspace_renderer.dart';
import 'dock_geometry.dart';
import 'dock_placement.dart';
import 'workspace.dart' show confirmDiscard;
import 'workspace_drawers.dart';
import 'workspace_layout_preferences.dart';

typedef _WorkspacePresentation = ({String layout, String mode});

/// Signed-in record workspace. A layout change rearranges the retained
/// placements. Only destination activation and explicit commands request data.
class PanelWorkspaceView extends StatefulWidget {
  const PanelWorkspaceView({
    super.key,
    required this.app,
    required this.session,
    required this.preferences,
    this.physicalKeyboard,
    this.tiled = false,
    this.actionOptions,
    this.applicationTitle,
    this.applicationActions,
    this.notificationsBuilder,
    this.windowName = 'main',
    this.windowActions = const [],
    this.controlsExit = true,
  });

  /// Return null to keep the placement or panel settings from metadata.
  final PanelActionBarConfig? Function(String placement)? actionOptions;
  final String? applicationTitle;
  final Widget? applicationActions;

  /// Optional content for Notifications in the scrollable right drawer.
  final WidgetBuilder? notificationsBuilder;
  final JuxAppController app;
  final DomainPanelSession session;
  final String windowName;
  final List<Widget> windowActions;
  final bool controlsExit;
  final WorkspaceLayoutPreferences preferences;

  /// Null until the host receives the first physical keyboard event.
  final bool? physicalKeyboard;
  final bool tiled;
  @override
  State<PanelWorkspaceView> createState() => _PanelWorkspaceViewState();
}

class _PanelWorkspaceViewState extends State<PanelWorkspaceView> {
  static const double _statusBarHeight = 44;
  late final AppLifecycleListener _lifecycle;
  final _presentation = ValueNotifier<_WorkspacePresentation>((
    layout: 'L1',
    mode: 'Default',
  ));
  DomainPanelSession get session => widget.session;
  PanelLayoutPreferences get prefs => widget.preferences.panels;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onExitRequested: () async =>
          !widget.controlsExit ||
              await widget.app.mayClosePanels(() => confirmDiscard(context))
          ? AppExitResponse.exit
          : AppExitResponse.cancel,
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _presentation.dispose();
    super.dispose();
  }

  final _drawers = WorkspaceDrawers();
  UxTargetPath get _path =>
      UxTargetPath.build([widget.app.appId, session.document.workspace.key]);
  final _keys = Expando<GlobalKey<_SurfaceState>>();
  VoidCallback? _settings;

  void _activate(String id) {
    if (!session.activate(id) && session.live) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            resolveSharedMessage(
              context,
              'workspace.activationFailed',
              fallback: 'Could not open this editor. Try again.',
            ),
          ),
        ),
      );
    }
  }

  // A saved comparison may be temporarily parked in a narrow tile.
  bool _comparing(String key) =>
      prefs.layoutFor(key) == 'L4A-compare' &&
      _fitsComparison(session.document.surfaces[key]!);

  void _reportRoute(RouteOutcome outcome) {
    if (!mounted || !session.live || outcome != RouteOutcome.unavailable) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          resolveSharedMessage(
            context,
            'workspace.routeUnavailable',
            fallback: 'This destination is unavailable.',
          ),
        ),
      ),
    );
  }

  Future<void> _back() async {
    final current = session;
    if (!current.canGoBack || _comparing(current.active.surface.key)) return;
    final result = await current.back(
      confirmDiscard: () => confirmDiscard(context),
      stillCurrent: () =>
          mounted &&
          session == current &&
          !_comparing(current.active.surface.key),
    );
    _reportRoute(result);
  }

  Future<bool> _reveal() async =>
      await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Reveal record?'),
          content: const Text(
            'The current filter hides this record. Clear the filter and show the record?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Reveal'),
            ),
          ],
        ),
      ) ??
      false;

  bool _fitsComparison(PanelSurface target) {
    final layout = target.layouts['L4A'];
    final state = _keys[session.active]?.currentState;
    return layout != null && state != null && state._fits(layout);
  }

  Future<ComparisonChoice> _chooseComparison(
    PanelSurface target,
    Object a,
    Object b,
  ) async {
    final fits = _fitsComparison(target);
    return await showModalBottomSheet<ComparisonChoice>(
          context: context,
          builder: (sheet) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                ListTile(
                  title: Text(target.title),
                  subtitle: Text('A · $a    B · $b'),
                ),
                if (fits)
                  ListTile(
                    key: const ValueKey('route-compare'),
                    leading: const Icon(Icons.compare_arrows),
                    title: const Text('Compare · L4A'),
                    onTap: () => Navigator.pop(sheet, ComparisonChoice.compare),
                  )
                else ...[
                  const ListTile(
                    title: Text('This window is too small for comparison.'),
                  ),
                  for (final (id, choice) in [
                    (a, ComparisonChoice.first),
                    (b, ComparisonChoice.second),
                  ])
                    ListTile(
                      title: Text('Open $id'),
                      onTap: () => Navigator.pop(sheet, choice),
                    ),
                ],
                ListTile(
                  title: const Text('Cancel'),
                  onTap: () => Navigator.pop(sheet, ComparisonChoice.cancel),
                ),
              ],
            ),
          ),
        ) ??
        ComparisonChoice.cancel;
  }

  Future<void> _openRoute() async {
    final current = session;
    final revision = current.actionRevision;
    var path = '';
    final input = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Open route'),
        content: SizedBox(
          width: 400,
          child: TextField(
            key: const ValueKey('workspace-path'),
            autofocus: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Workspace path',
              helperText: 'Opens in the current domain',
            ),
            onChanged: (value) => path = value,
            onSubmitted: (value) => Navigator.pop(dialog, value),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, path),
            child: const Text('Open'),
          ),
        ],
      ),
    );
    if (!mounted ||
        current != session ||
        current.actionRevision != revision ||
        input == null) {
      return;
    }
    var enterCompare = false;
    final result = await current.openRoute(
      input,
      comparisonFits: _fitsComparison,
      chooseComparison: (surface, a, b) async {
        final choice = await _chooseComparison(surface, a, b);
        enterCompare = choice == ComparisonChoice.compare;
        return choice;
      },
      confirmReveal: _reveal,
      confirmDiscard: () => confirmDiscard(context),
      comparing: _comparing,
      stillCurrent: () => mounted && session == current,
    );
    if (result == RouteOutcome.opened &&
        enterCompare &&
        mounted &&
        current == session) {
      await prefs.chooseLayout(current.active.surface.key, 'L4A-compare');
    }
    _reportRoute(result);
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      if (session.document.routes.routes.isNotEmpty) ...{
        const SingleActivator(LogicalKeyboardKey.keyL, meta: true): _openRoute,
        const SingleActivator(LogicalKeyboardKey.keyL, control: true):
            _openRoute,
        const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): _back,
      },
    },
    child: _workspace(),
  );

  Widget _workspace() => StateRenderer<DomainPanelSession>(
    router: session.router,
    handle: session.handle,
    builder: (context, state) => ListenableBuilder(
      listenable: prefs,
      builder: (context, _) => _drawers.scaffold(
        context,
        path: _path,
        workspace: session.document.workspace.title,
        applicationTitle: widget.applicationTitle,
        applicationActions: widget.applicationActions,
        showAccount: !session.isPreview,
        notificationsBuilder: widget.notificationsBuilder,
        onSettings: () => _settings?.call(),
        onOpenRoute: session.document.routes.routes.isEmpty ? null : _openRoute,
        backAction: () =>
            session.document.routes.routes.isNotEmpty &&
                session.canGoBack &&
                !_comparing(session.active.surface.key)
            ? _back
            : null,
        windowActions: widget.windowActions,
        onChangeDomain: () => widget.app.changeDomain(
          name: widget.windowName,
          confirmDiscard: () => confirmDiscard(context),
        ),
        onSignOut: () => widget.app.signOut(
          confirmDiscard: () => confirmDiscard(context, signingOut: true),
        ),
        onPassword: () => showDialog<bool>(
          context: context,
          builder: (_) =>
              ChangePasswordDialog(onSubmit: session.client.changePassword),
        ),
        destinations: [
          for (final d in session.document.workspace.destinations)
            ListTile(
              title: Text(d.label),
              selected: session.destination == d.id,
              onTap: () {
                _drawers.closeNavigation();
                _activate(d.id);
              },
            ),
        ],
        body: AdaptiveWorkspaceRenderer(
          bar: session.document.workspace.bar,
          fabBottomInset: _statusBarHeight,
          preferenceController: widget.preferences,
          onNavigationPressed: _drawers.openNavigation,
          onGlobalActionsPressed: () =>
              _keys[session.active]?.currentState?.showLayouts(),
          accountButton: session.isPreview
              ? const SizedBox.shrink()
              : _drawers.accountButton(context, _path),
          layout: (geometry, size, settings, _, _) {
            _settings = settings;
            final placement = geometry.resolvedPlacement;
            final panelBounds = Rect.fromLTRB(
              geometry.surfaceBounds.left,
              geometry.surfaceBounds.top,
              geometry.surfaceBounds.right,
              geometry.surfaceBounds.bottom - _statusBarHeight,
            );
            return Stack(
              children: [
                Positioned.fromRect(
                  rect: panelBounds,
                  child: Padding(
                    padding: geometry.panelInsets,
                    child: Builder(
                      builder: (context) {
                        final bars = WorkspaceBars.maybeOf(context)!.capacity;
                        if (bars < 2) {
                          return const Center(
                            child: Text(
                              'Widen the window to use this workspace.',
                            ),
                          );
                        }
                        return IndexedStack(
                          index: session.opened.toList().indexOf(
                            session.active,
                          ),
                          sizing: StackFit.expand,
                          children: [
                            for (final editor in session.opened)
                              _Surface(
                                key: _keys[editor] ??=
                                    GlobalKey<_SurfaceState>(),
                                editor: editor,
                                actionOptions: widget.actionOptions,
                                bars: bars,
                                geometry: geometry,
                                keyboard: widget.physicalKeyboard == true,
                                // A temporary tile must not erase the full-width layout.
                                ready:
                                    widget.physicalKeyboard != null &&
                                    !widget.tiled,
                                preferences: prefs,
                                active: session.active == editor,
                                onPresentationChanged: _setPresentation,
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                if (placement != DockPlacement.hiddenDrawer)
                  Positioned.fromRect(
                    rect: geometry.dockBounds,
                    child: _dock(geometry),
                  ),
                Positioned.fromRect(
                  rect: Rect.fromLTRB(
                    geometry.surfaceBounds.left,
                    panelBounds.bottom,
                    geometry.surfaceBounds.right,
                    geometry.surfaceBounds.bottom,
                  ),
                  child: _WorkspaceStatusBar(
                    app: widget.app,
                    session: session,
                    presentation: _presentation,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );

  Widget _dock(DockGeometry geometry) {
    final entries = session.document.workspace.destinations;
    final side = geometry.resolvedPlacement.isSide;
    final areas = geometry.dockUsableSections;
    final largest = areas.isEmpty
        ? Rect.zero
        : areas.reduce(
            (a, b) =>
                (side ? a.height >= b.height : a.width >= b.width) ? a : b,
          );
    return Material(
      key: ValueKey(geometry.resolvedPlacement.name),
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: largest.shift(-geometry.dockBounds.topLeft),
            child: SingleChildScrollView(
              scrollDirection: side ? Axis.vertical : Axis.horizontal,
              child: Flex(
                direction: side ? Axis.vertical : Axis.horizontal,
                children: [
                  for (final (i, d) in entries.indexed)
                    IconButton(
                      key: ValueKey('destination-${d.id}'),
                      tooltip: d.label,
                      isSelected: session.destination == d.id,
                      style: session.destination == d.id
                          ? IconButton.styleFrom(
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .secondaryContainer,
                            )
                          : null,
                      icon: Icon(
                        [
                              Icons.table_chart_outlined,
                              Icons.schema_outlined,
                              Icons.view_column_outlined,
                              Icons.list_alt_outlined,
                            ].elementAtOrNull(i) ??
                            Icons.grid_view,
                      ),
                      onPressed: () => _activate(d.id),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _setPresentation(_WorkspacePresentation presentation) {
    if (_presentation.value != presentation) {
      _presentation.value = presentation;
    }
  }
}

class _Surface extends StatefulWidget {
  const _Surface({
    super.key,
    required this.editor,
    required this.actionOptions,
    required this.bars,
    required this.geometry,
    required this.keyboard,
    required this.ready,
    required this.preferences,
    required this.active,
    required this.onPresentationChanged,
  });
  final RecordPanels editor;
  final PanelActionBarConfig? Function(String placement)? actionOptions;
  final int bars;
  final bool keyboard, ready, active;
  final PanelLayoutPreferences preferences;
  final DockGeometry geometry;
  final ValueChanged<_WorkspacePresentation> onPresentationChanged;
  @override
  State<_Surface> createState() => _SurfaceState();
}

class _SurfaceState extends State<_Surface> {
  RecordPanels get editor => widget.editor;
  PanelSurface get surface => editor.surface;
  SurfaceController get owner => editor.owner;
  final _modes = <String, PanelMode>{};
  bool get _compareRequested =>
      widget.preferences.layoutFor(surface.key) == 'L4A-compare';
  bool get _comparing {
    final layout = surface.layouts['L4A'];
    return _compareRequested && layout != null && _fits(layout);
  }

  String? get _preferredLayout =>
      _compareRequested ? 'L4A' : widget.preferences.layoutFor(surface.key);
  (String, int)? _threshold;
  String _comparisonFocus = 'collectionA';
  final _focusRoot = FocusNode(skipTraversal: true, canRequestFocus: false);
  FocusNode? _editorFocus;
  bool _lastCompare = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_rememberFocus);
  }

  void _rememberFocus() {
    if (!mounted || !widget.active || _lastCompare) return;
    final node = FocusManager.instance.primaryFocus;
    if (node != null && node.ancestors.contains(_focusRoot)) {
      _editorFocus = node;
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_rememberFocus);
    _focusRoot.dispose();
    super.dispose();
  }

  SurfaceStackSizing? _stack(PanelArrangement layout) {
    if (layout.geometry.topSlot != null) {
      return SurfaceStackSizing.forTopRow(layout);
    }
    if (layout.code != 'L4') return null;
    SurfacePanelHeight limit(String key) {
      final rule = layout.heights[key];
      return SurfacePanelHeight(
        minimum: rule?.minimum.toDouble() ?? 160,
        tolerance: rule?.tolerance.toDouble() ?? 0,
        locked: rule?.locked ?? false,
      );
    }

    return SurfaceStackSizing(
      top: limit('center'),
      bottom: limit('subpanel'),
      allowResize: layout.resizeStack,
    );
  }

  bool _fits(PanelArrangement l) =>
      widget.bars >= l.minimumBars &&
      (l.geometry.topSlot == null ||
          widget.geometry.surfaceBounds.height -
                  _PanelWorkspaceViewState._statusBarHeight -
                  widget.geometry.panelInsets.vertical >=
              _stack(l)!.minimumHeight) &&
      (!l.geometry.fixedEqualRows ||
          widget.geometry.surfaceBounds.height -
                  _PanelWorkspaceViewState._statusBarHeight -
                  widget.geometry.panelInsets.vertical >=
              320) &&
      (l.code != 'L4' ||
          widget.geometry.resolvedPlacement.isSide &&
              widget.keyboard &&
              widget.geometry.surfaceBounds.height -
                      _PanelWorkspaceViewState._statusBarHeight -
                      widget.geometry.panelInsets.vertical >=
                  _stack(l)!.minimumHeight);

  Future<void> showLayouts() async {
    if (!mounted ||
        !widget.active ||
        !editor.active ||
        surface.userLayouts.isEmpty) {
      return;
    }
    final copyingComparison = _comparing;
    String? currentPath() =>
        _comparing ? editor.session.comparisonPath : editor.session.recordPath;
    final path = currentPath();
    final revision = editor.session.actionRevision;
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('Layout')),
            for (final code in surface.userLayouts)
              Builder(
                builder: (context) {
                  final available = _fits(surface.layouts[code]!);
                  return ListTile(
                    key: ValueKey('choose-$code'),
                    title: Text(
                      code == 'L1' ? 'Focus · L1' : 'Workspace · $code',
                    ),
                    subtitle: available
                        ? null
                        : const Text(
                            'Unavailable at the current window size or dock mode.',
                          ),
                    leading: Icon(switch (code) {
                      'L1' => Icons.crop_square,
                      'L2' => Icons.view_column_outlined,
                      'L3' => Icons.view_week_outlined,
                      _ => Icons.view_quilt_outlined,
                    }),
                    enabled: available,
                    selected:
                        _layout.code == code && (code != 'L4A' || !_comparing),
                    onTap: () => Navigator.pop(context, code),
                  );
                },
              ),
            if (surface.userLayouts.contains('L4A'))
              ListTile(
                key: const ValueKey('choose-L4A-compare'),
                title: const Text('Compare · L4A'),
                subtitle: _fits(surface.layouts['L4A']!)
                    ? null
                    : const Text('Unavailable at the current window size.'),
                leading: const Icon(Icons.compare_arrows),
                enabled: _fits(surface.layouts['L4A']!),
                selected: _layout.code == 'L4A' && _comparing,
                onTap: () => Navigator.pop(context, 'L4A-compare'),
              ),
            if (path != null)
              ListTile(
                key: ValueKey(
                  copyingComparison
                      ? 'copy-comparison-path'
                      : 'copy-record-path',
                ),
                leading: const Icon(Icons.link),
                title: Text(
                  copyingComparison
                      ? 'Copy comparison path'
                      : 'Copy record path',
                ),
                subtitle: Text(path),
                onTap: () => Navigator.pop(context, 'copy-path'),
              ),
          ],
        ),
      ),
    );
    if (selected == 'copy-path') {
      if (!mounted ||
          !widget.active ||
          !editor.active ||
          _comparing != copyingComparison ||
          path == null ||
          revision != editor.session.actionRevision ||
          currentPath() != path) {
        return;
      }
      await Clipboard.setData(ClipboardData(text: path));
      if (mounted && editor.active) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              copyingComparison
                  ? 'Comparison path copied.'
                  : 'Record path copied.',
            ),
          ),
        );
      }
      return;
    }
    final compare = selected == 'L4A-compare';
    final layoutCode = compare ? 'L4A' : selected;
    if (!mounted ||
        !widget.active ||
        !editor.active ||
        layoutCode == null ||
        !_fits(surface.layouts[layoutCode]!)) {
      return;
    }
    if (compare) {
      final pair = editor.comparison;
      await pair.ready;
      if (!mounted ||
          !widget.active ||
          !editor.active ||
          revision != editor.session.actionRevision ||
          !_fits(surface.layouts['L4A']!)) {
        return;
      }
      pair.resume();
    }
    await widget.preferences.chooseLayout(
      surface.key,
      compare ? 'L4A-compare' : layoutCode,
    );
  }

  PanelArrangement get _layout =>
      surface.resolve(widget.bars, _fits, preferred: _preferredLayout);

  @override
  Widget build(BuildContext context) => StateRenderer<SurfaceController>(
    router: editor.session.router,
    handle: owner.handle,
    builder: (context, _) {
      final prefs = widget.preferences;
      final storedPreferred = prefs.layoutFor(surface.key);
      final preferred = _preferredLayout;
      final layout = _layout;
      if (preferred != null && layout.code != preferred && widget.ready) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              widget.ready &&
              prefs.layoutFor(surface.key) == storedPreferred &&
              _layout.code != preferred) {
            unawaited(prefs.chooseLayout(surface.key, null));
          }
        });
      }
      final threshold = (layout.code, layout.modeThreshold(widget.bars));
      if (threshold != _threshold) {
        _threshold = threshold;
        _modes.clear();
      }
      _reportPresentation(layout);
      return Focus(focusNode: _focusRoot, child: _panels(layout));
    },
  );

  void _reportPresentation(PanelArrangement layout) {
    if (!widget.active) return;
    final panel =
        owner.activePanel ?? owner.recentPanels.firstOrNull ?? 'collection';
    final mode =
        _modes[panel] ??
        layout.modes(widget.bars)[panel] ??
        PanelMode.defaultMode;
    final presentation = (
      layout: layout.code,
      mode: _comparing && layout.code == 'L4A'
          ? 'Compare'
          : mode == PanelMode.special
          ? 'Special'
          : 'Default',
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.active) widget.onPresentationChanged(presentation);
    });
  }

  Widget _panels(PanelArrangement layout) {
    final compare = _comparing && layout.code == 'L4A';
    if (_lastCompare && !compare) {
      final restore = _editorFocus;
      // The retained panel requests its own focus in a post-frame callback.
      // Restore the actual input after the reparented focus group is ready.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        scheduleMicrotask(() {
          if (mounted &&
              widget.active &&
              !_lastCompare &&
              restore?.context != null &&
              restore!.canRequestFocus) {
            restore.requestFocus();
          }
        });
      });
    }
    _lastCompare = compare;
    final comparison = compare || editor.hasComparison
        ? editor.comparison
        : null;
    final defs = {
      ...surface.placements,
      if (comparison != null)
        for (final suffix in ['A', 'B'])
          for (final key in ['collection', 'related'])
            '$key$suffix': surface.placements[key]!,
    };
    bool available(String key) =>
        defs.containsKey(key) && (key != 'form' || owner.currentVisit != null);
    final navigationRecent = owner.recentPanels.where(available).toList();
    final current = owner.activePanel;
    var active = compare
        ? _comparisonFocus
        : current != null && available(current)
        ? current
        : navigationRecent.firstOrNull;
    // In L3, Related and Form occupy one slot. Paging Related in L4 must
    // not hide a retained edit when the user returns from comparison.
    final recent = [
      if (owner.currentVisit != null && active != 'form') 'form',
      ?active,
      ...navigationRecent.where((key) => key != active && key != 'form'),
    ];
    final visible = compare
        ? {
            'leftTop': 'collectionA',
            'leftBottom': 'relatedA',
            'rightTop': 'collectionB',
            'rightBottom': 'relatedB',
          }
        : layout.visible(recent);
    if (!visible.containsValue(active) && visible.containsValue('form')) {
      active = 'form';
    }
    final geometry = widget.geometry;
    final columns = layout.geometry.columns;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final fab = geometry.buttons?.fab;
    final top = layout.geometry.topSlot;
    final first =
        top?.key ?? (rtl ? columns.last : columns.first).slots.first.key;
    final last =
        top?.key ?? (rtl ? columns.first : columns.last).slots.first.key;
    final lastBottom = (rtl ? columns.first : columns.last).slots.last.key;
    final corners = geometry.cornerReservations;
    final slots = {
      ...visible,
      for (final key in defs.keys)
        if (!visible.containsValue(key)) 'parked-$key': key,
    };
    final activeSlot = visible.entries
        .where((entry) => entry.value == active)
        .map((entry) => entry.key)
        .firstOrNull;
    final modes = {...layout.modes(widget.bars), ..._modes};
    final caller = navigationRecent.where((key) => key != active).firstOrNull;
    Widget panel(String slot, String key) {
      final p = defs[key]!;
      final second = key.endsWith('B');
      final firstSide = key.endsWith('A');
      final side = second || firstSide;
      final panelEditor = firstSide
          ? comparison!.a
          : second
          ? comparison!.b
          : editor;
      final viewKey = firstSide ? p.key : key;
      final panelOwner = panelEditor.owner;
      final placementKey = p.key;
      final mode = side ? _modes[key] ?? PanelMode.special : modes[key]!;
      final back =
          key == active &&
          caller != null &&
          !visible.containsValue(caller) &&
          surface.transition(key, 'back', layout.code) != null;
      return BoundPanel<SurfaceController>(
        key: ValueKey('panel-$viewKey'),
        router: panelEditor.session.router,
        handle: panelOwner.handle,
        placement: p,
        renderer: RecordDataPanel.workspace(
          (
            title: geometry.titleBarHeight,
            font: geometry.titleFontSize ?? 16,
            toolbar: geometry.toolbarHeight,
          ),
          actionOptions: widget.actionOptions?.call(viewKey),
          pendingChoices: panelOwner.typeChoices,
          // Let the last input scroll clear of Global actions in its slot.
          formBottomInset:
              slot == lastBottom &&
                  fab != null &&
                  geometry.surfaceBounds.overlaps(fab)
              ? fab.height
              : 0,
          paginationRightInset: slot == lastBottom && fab != null
              ? (geometry.surfaceBounds.right - fab.left + 8)
                    .clamp(0.0, geometry.surfaceBounds.width)
                    .toDouble()
              : 0,
          corners: EdgeInsets.only(
            left: slot == first ? corners.left : 0,
            right: slot == last ? corners.right : 0,
          ),
        ),
        visit: (o) => (
          panelEditor.session.actionRevision,
          _preferredLayout,
          _comparing,
          o.currentVisit,
          o.selectedRecordId,
          widget.active,
          visible[slot],
          mode,
          o.getCollectionViewPreference(placementKey),
        ),
        project: (_) => _project(
          p,
          mode,
          back,
          layout.code,
          panelEditor: panelEditor,
          keyOverride: side ? viewKey : null,
          labelOverride: side ? '${second ? 'B' : 'A'} · ${p.label}' : null,
          readOnly: compare,
        ),
        dispatch: (_, action) {
          if (widget.active && visible[slot] == key) {
            unawaited(
              panelEditor.dispatch(
                action,
                layout.code,
                () => confirmDiscard(context),
                readOnly: compare,
                stillCurrent: () =>
                    mounted &&
                    widget.active &&
                    _layout.code == layout.code &&
                    compare == (_comparing && layout.code == 'L4A'),
              ),
            );
          }
        },
        request: (_, view, event) {
          if (!widget.active || visible[slot] != key) return;
          switch (event) {
            case ChangeCollection(:final query):
              panelEditor.changeCollection(placementKey, query);
            case ChangeCollectionView(:final preference):
              panelEditor.changeCollectionView(placementKey, preference);
            case ChangeMode():
              setState(
                () => _modes[compare ? key : placementKey] =
                    mode == PanelMode.special
                    ? PanelMode.defaultMode
                    : PanelMode.special,
              );
            case RetryRead():
              if (p.relationship != null) {
                unawaited(panelOwner.loadRelated(force: true));
              } else {
                unawaited(panelOwner.load(force: true));
              }
            case ResolveConflict(:final field, :final useRemote):
              owner.resolveConflict(
                field,
                view.conflicts[field]!,
                view.visit!,
                useRemote: useRemote,
              );
          }
        },
      );
    }

    return JuxSurfaceLayout(
      surfaceKey: surface.key,
      layout: layout.geometry.kind,
      activeSlot: activeSlot,
      activePanelIdentity: active,
      allowPanelFocus: widget.active,
      onPanelActivated: (key) {
        if (widget.active && visible.containsValue(key)) {
          if (compare) {
            if (_comparisonFocus != key) setState(() => _comparisonFocus = key);
            final side = key.endsWith('B') ? comparison!.b : comparison!.a;
            side.owner.activatePanel(defs[key]!.key);
          } else {
            owner.activatePanel(key);
          }
        }
      },
      splitScope: '${surface.key}.${layout.code}',
      allowColumnResize: layout.resizeColumns,
      columnWidths: {
        for (final e in layout.widths.entries)
          e.key: SurfaceColumnWidth(
            minimumBars: e.value.minimum,
            toleranceBars: e.value.tolerance,
            locked: e.value.locked,
          ),
      },
      stackSizing: _stack(layout),
      initialCenterShare: layout.initialCenterShare ?? .5,
      columnIdentities: {for (final c in layout.geometry.columns) c.key: c.key},
      panelIdentities: slots,
      panelLabels: {for (final e in slots.entries) e.key: defs[e.value]!.label},
      panels: {for (final e in slots.entries) e.key: panel(e.key, e.value)},
    );
  }

  PanelView _project(
    PanelPlacementDef p,
    PanelMode mode,
    bool back,
    String layout, {
    RecordPanels? panelEditor,
    String? keyOverride,
    String? labelOverride,
    bool readOnly = false,
  }) {
    final editor = panelEditor ?? this.editor;
    final owner = editor.owner;
    final key = p.key;
    final form = key == 'form';
    final input = editor.inputs(p);
    final collection = p.content.definition.uix == UIX.collectionPanel
        ? editor.collection(key)
        : null;
    final page = collection?.page;
    final tables = key == 'collection' && editor.model == 'tablex';
    final rows = collection == null
        ? const <Map<String, dynamic>>[]
        : collection.rows.sublist(collection.page.start, collection.page.end);
    final error = switch (key) {
      'related' => owner.relatedError,
      'mapx' => owner.relatedMapError,
      'collection' =>
        owner.loadError == null ? editor.notice : 'Could not load records.',
      'form' =>
        owner.saveError == null
            ? null
            : 'Save failed. Review your changes and retry.',
      _ => null,
    };
    return PanelView(
      placement: p,
      keyOverride: keyOverride,
      labelOverride: labelOverride,
      mode: mode,
      viewPreference: editor.collectionViewPreference(key),
      visit: owner.currentVisit,
      draftRevision: owner.draftRevision,
      selectedId: input['selectedId'] ?? input['recordId'],
      parentId: input['parentId'],
      saving: input['saving'] == true,
      loading: p.relationship != null ? owner.relatedLoading : owner.isLoading,
      panelIssue: error == null
          ? null
          : PanelIssue(
              code: 'panel.$key.error',
              scope: PanelIssueScope.panel,
              placement: key,
              fallback: error,
            ),
      fieldIssues: form ? editor.issues : const {},
      canRetry: error != null && !form && error != editor.notice,
      enabled: (event) => editor.enabled(
        p.events[event]!.action,
        orderedRows: key == 'collection' ? collection?.rows : null,
      ),
      conflicts: form ? owner.conflicts : const {},
      recovery: null,
      rows: editor.collectionDisplayRows(p, rows),
      collectionPage: page,
      rowSummaries: tables ? editor.tableCardSummaries(rows) : const {},
      record: form
          ? input['draft'] as Map<String, dynamic>?
          : key == 'inspection'
          ? owner.selectedRecord
          : null,
      choices: form
          ? editor.choices
          : collection == null
          ? editor.displayChoices(p)
          : const {},
      permitted: (event) =>
          event == 'changeMode' ||
          (event != 'back' || back) &&
              editor.permits(key, event, layout, readOnly: readOnly),
    );
  }
}

/// Read-only presentation is independent of the presence of an editable Form.
extension RecordPanelDisplay on RecordPanels {
  Map<String, Map<Object, String>> displayChoices(PanelPlacementDef placement) {
    final definition = placement.content.definition;
    final contract = session.models[definition.dataSchemaRef]!;
    final labels = <String, Map<Object, String>>{};
    for (final field in definition.fields) {
      final grant = contract.editors[field.key];
      if (grant == null) continue;
      // Inspectors opt in per field. Collections have no source binding and
      // derive compact labels from the authorized model's catalog.
      final catalog = definition.uix == UIX.collectionPanel
          ? grant.catalog
          : placement.content.choices[field.key];
      if (catalog != null) {
        labels[field.key] = session.catalogs[catalog.group]!;
      } else if (grant.controls.contains('datatypex')) {
        labels[field.key] = session.dataTypes;
      } else if (grant.controls.contains('parent_table') ||
          grant.controls.contains('parent_model')) {
        final parent = grant.controls.contains('parent_table')
            ? 'tablex'
            : 'modelx';
        final parentModel = session.models[parent];
        if (parentModel == null) continue;
        final snapshot = session.db.getModelSnapshot(parentModel.owner.i);
        if (snapshot == null || snapshot.isStale) continue;
        labels[field.key] = {
          for (final row in snapshot.root.rowsByCode)
            row['i'] as Object: row['n'].toString(),
        };
      }
    }
    return labels;
  }

  /// Project labels after filtering and paging. Selection and writes keep IDs.
  List<Map<String, dynamic>> collectionDisplayRows(
    PanelPlacementDef placement,
    List<Map<String, dynamic>> rows,
  ) {
    if (rows.isEmpty) return rows;
    final labels = displayChoices(placement);
    if (labels.isEmpty) return rows;
    return [
      for (final row in rows)
        {
          ...row,
          for (final entry in labels.entries)
            entry.key: ?entry.value[row[entry.key]],
        },
    ];
  }

  Map<Object, CollectionRowSummary> tableCardSummaries(
    List<Map<String, dynamic>> rows,
  ) {
    final fields =
        surface.placements['form']?.content.definition.fields ?? const [];
    final typeSet = fields
        .where((field) => field.key == 'ttx')
        .firstOrNull
        ?.resolvedDimensionSet;
    final formatAxis = typeSet?.axes
        .where((axis) => axis.key == 'format')
        .firstOrNull;
    final labels = {
      if (formatAxis != null)
        for (final option in formatAxis.options) option.key: option.label,
    };
    final active = session.catalogs[typeSet?.typexGroup];
    final formats = <BigInt, String?>{};
    if (typeSet != null && active != null) {
      for (final type in typeSet.rows) {
        final id = BigInt.from(type.i);
        if (active.containsKey(id)) {
          formats[id] = labels[type.values['format']];
        }
      }
    }
    final counts = session.tableColumnCounts;
    return {
      for (final row in rows)
        if (row['i'] case final Object id)
          id: _tableCardSummary(
            counts == null ? null : counts[id.toString()] ?? 0,
            formats[row['ttx']],
          ),
    };
  }

  CollectionRowSummary _tableCardSummary(int? count, String? typeLabel) {
    final countText = count == null
        ? '—'
        : '$count column${count == 1 ? '' : 's'}';
    final countSemantics = count != null
        ? countText
        : session.tableColumnCountsLoading
        ? 'Column count is loading'
        : 'Column count is unavailable';
    return CollectionRowSummary(
      topTrailing: countText,
      topSemantics: countSemantics,
      bottomTrailing: typeLabel ?? '—',
      bottomSemantics: typeLabel ?? 'ID type unknown',
    );
  }
}

class _WorkspaceStatusBar extends StatelessWidget {
  const _WorkspaceStatusBar({
    required this.app,
    required this.session,
    required this.presentation,
  });

  final JuxAppController app;
  final DomainPanelSession session;
  final ValueListenable<_WorkspacePresentation> presentation;

  @override
  Widget build(BuildContext context) {
    final editor = session.active;
    return StateRenderer<SurfaceController>(
      key: ValueKey(editor.owner.handle),
      router: session.router,
      handle: editor.owner.handle,
      builder: (context, owner) => ValueListenableBuilder(
        valueListenable: presentation,
        builder: (context, _WorkspacePresentation value, _) {
          final state = owner.isSaving
              ? 'Saving'
              : owner.hasChanges
              ? 'Unsaved changes'
              : owner.currentVisit != null
              ? 'Editing'
              : 'Saved';
          final domain = app.domainName(session.domain) ?? 'Working domain';
          final layout = value.layout == 'L1'
              ? 'Focus · L1'
              : 'Workspace · ${value.layout}';
          return Material(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Semantics(
                  identifier: 'workspace-status',
                  child: Text(
                    '$state  ·  $domain  ·  $layout  ·  ${value.mode}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
