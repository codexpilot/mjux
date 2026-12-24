import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:jcore/jux.dart';
import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';

import '../control/change_password.dart';
import '../layout/bar_layout.dart';
import '../layout/surface_panel_layout.dart';
import '../panel/record_data_panel.dart';
import '../renderer/panel_renderer.dart';
import '../renderer/renderer.dart';
import 'adaptive_workspace_renderer.dart';
import 'dock_geometry.dart';
import 'dock_placement.dart';
import 'workspace.dart' show confirmDiscard;
import 'workspace_layout_preferences.dart';

/// Signed-in record workspace. A layout change rearranges the retained
/// placements. Only destination activation and explicit commands request data.
class PanelWorkspaceView extends StatefulWidget {
  const PanelWorkspaceView({
    super.key,
    required this.app,
    required this.session,
    required this.preferences,
    this.physicalKeyboard,
  });
  final JuxAppController app;
  final DomainPanelSession session;
  final WorkspaceLayoutPreferences preferences;
  final Stream<bool>? physicalKeyboard;
  @override
  State<PanelWorkspaceView> createState() => _PanelWorkspaceViewState();
}

class _PanelWorkspaceViewState extends State<PanelWorkspaceView> {
  late final AppLifecycleListener _lifecycle;
  DomainPanelSession get session => widget.session;
  PanelLayoutPreferences get prefs => widget.preferences.panels;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onExitRequested: () async =>
          await session.mayLeave(() => confirmDiscard(context))
          ? AppExitResponse.exit
          : AppExitResponse.cancel,
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _account(String key) async {
    switch (key) {
      case 'domain':
        await widget.app.changeDomain(
          confirmDiscard: () => confirmDiscard(context),
        );
      case 'signOut':
        await widget.app.signOut(
          confirmDiscard: () => confirmDiscard(context, signingOut: true),
        );
      case 'password':
        await showDialog<bool>(
          context: context,
          builder: (_) =>
              ChangePasswordDialog(onSubmit: session.client.changePassword),
        );
    }
  }

  final _scaffold = GlobalKey<ScaffoldState>();
  final _keys = <RecordPanels, GlobalKey<_SurfaceState>>{};
  VoidCallback? _settings;

  Widget _navigation() => Drawer(
    child: SafeArea(
      child: ListView(
        children: [
          for (final d in session.document.workspace.destinations)
            ListTile(
              title: Text(d.label),
              selected: session.destination == d.id,
              onTap: () {
                _scaffold.currentState?.closeDrawer();
                session.activate(d.id);
              },
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.settings_outlined),
            title: const Text('Dock settings'),
            onTap: () {
              _scaffold.currentState?.closeDrawer();
              _settings?.call();
            },
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => StateRenderer<DomainPanelSession>(
    router: session.router,
    handle: session.handle,
    builder: (context, state) => StreamBuilder<bool>(
      stream: widget.physicalKeyboard,
      builder: (context, snapshot) => ListenableBuilder(
        listenable: prefs,
        builder: (context, _) => Scaffold(
          key: _scaffold,
          drawer: _navigation(),
          body: AdaptiveWorkspaceRenderer(
            bar: session.document.workspace.bar,
            preferenceController: widget.preferences,
            onNavigationPressed: () => _scaffold.currentState?.openDrawer(),
            onGlobalActionsPressed: () =>
                _keys[session.active]?.currentState?.showLayouts(),
            accountButton: PopupMenuButton<String>(
              tooltip: 'Account',
              icon: const Icon(Icons.account_circle),
              onSelected: _account,
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'domain', child: Text('Change domain')),
                PopupMenuItem(
                  value: 'password',
                  child: Text('Change password'),
                ),
                PopupMenuItem(value: 'signOut', child: Text('Sign out')),
              ],
            ),
            layout: (geometry, size, settings, _, _) {
              _settings = settings;
              final placement = geometry.resolvedPlacement;
              return Stack(
                children: [
                  Positioned.fromRect(
                    rect: geometry.surfaceBounds,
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
                                  key: _keys.putIfAbsent(
                                    editor,
                                    () => GlobalKey<_SurfaceState>(),
                                  ),
                                  editor: editor,
                                  bars: bars,
                                  geometry: geometry,
                                  keyboard:
                                      snapshot.data == true &&
                                      !snapshot.hasError,
                                  ready:
                                      widget.physicalKeyboard == null ||
                                      snapshot.connectionState !=
                                          ConnectionState.waiting,
                                  preferences: prefs,
                                  active: session.active == editor,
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
                ],
              );
            },
          ),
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
                      onPressed: () => session.activate(d.id),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Surface extends StatefulWidget {
  const _Surface({
    super.key,
    required this.editor,
    required this.bars,
    required this.geometry,
    required this.keyboard,
    required this.ready,
    required this.preferences,
    required this.active,
  });
  final RecordPanels editor;
  final int bars;
  final bool keyboard, ready, active;
  final PanelLayoutPreferences preferences;
  final DockGeometry geometry;
  @override
  State<_Surface> createState() => _SurfaceState();
}

class _SurfaceState extends State<_Surface> {
  RecordPanels get editor => widget.editor;
  PanelSurface get surface => editor.surface;
  SurfaceController get owner => editor.owner;
  final _modes = <String, PanelMode>{};
  (String, int)? _threshold;

  SurfaceStackSizing? _stack(PanelArrangement layout) {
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
      (l.code != 'L4' ||
          widget.geometry.resolvedPlacement.isSide &&
              widget.keyboard &&
              widget.geometry.surfaceBounds.height -
                      widget.geometry.panelInsets.vertical >=
                  _stack(l)!.minimumHeight);

  Future<void> showLayouts() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('Layout')),
            for (final code in surface.userLayouts)
              ListTile(
                key: ValueKey('choose-$code'),
                title: Text(code),
                leading: Icon(
                  code == 'L4' ? Icons.view_quilt_outlined : Icons.crop_square,
                ),
                enabled: _fits(surface.layouts[code]!),
                selected: _layout.code == code,
                onTap: () => Navigator.pop(context, code),
              ),
          ],
        ),
      ),
    );
    if (!mounted ||
        !widget.active ||
        selected == null ||
        !_fits(surface.layouts[selected]!)) {
      return;
    }
    await widget.preferences.chooseLayout(surface.key, selected);
  }

  PanelArrangement get _layout => surface.resolve(
    widget.bars,
    _fits,
    preferred: widget.preferences.layoutFor(surface.key),
  );

  @override
  Widget build(BuildContext context) => StateRenderer<SurfaceController>(
    router: editor.session.router,
    handle: owner.handle,
    builder: (context, _) {
      final prefs = widget.preferences;
      final preferred = prefs.layoutFor(surface.key);
      final layout = _layout;
      if (preferred != null && layout.code != preferred && widget.ready) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              prefs.layoutFor(surface.key) == preferred &&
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
      return _panels(layout);
    },
  );

  Widget _panels(PanelArrangement layout) {
    final recent = owner.recentPanels
        .where((key) => key != 'form' || owner.currentVisit != null)
        .toList();
    final visible = layout.visible(recent);
    final geometry = widget.geometry;
    final columns = layout.geometry.columns;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final first = (rtl ? columns.last : columns.first).slots.first.key;
    final last = (rtl ? columns.first : columns.last).slots.first.key;
    final corners = geometry.cornerReservations;
    final defs = surface.placements;
    final slots = {
      ...visible,
      for (final key in defs.keys)
        if (!visible.containsValue(key)) 'parked-$key': key,
    };
    final modes = {...layout.modes(widget.bars), ..._modes};
    final active = recent.firstOrNull;
    final caller = recent.skip(1).firstOrNull;
    Widget panel(String slot, String key) {
      final p = defs[key]!;
      final mode = modes[key]!;
      final options = [
        for (final option in layout.slots[slot] ?? const <String>[])
          if (option != 'form' || owner.currentVisit != null) defs[option]!,
      ];
      final back =
          key == active &&
          caller != null &&
          !visible.containsValue(caller) &&
          surface.transition(key, 'back', layout.code) != null;
      return BoundPanel<SurfaceController>(
        key: ValueKey('panel-$key'),
        router: editor.session.router,
        handle: owner.handle,
        placement: p,
        renderer: RecordDataPanel(
          (
            title: geometry.titleBarHeight,
            font: geometry.titleFontSize ?? 16,
            toolbar: geometry.toolbarHeight,
          ),
          options,
          editor.reveal,
          corners: EdgeInsets.only(
            left: slot == first ? corners.left : 0,
            right: slot == last ? corners.right : 0,
          ),
        ),
        visit: (o) => (
          o.currentVisit,
          o.selectedRecordId,
          widget.active,
          visible[slot],
          mode,
        ),
        project: (_) => _project(p, mode, back),
        dispatch: (_, action) {
          if (widget.active && visible[slot] == key) {
            unawaited(
              editor.dispatch(
                action,
                layout.code,
                () => confirmDiscard(context),
              ),
            );
          }
        },
        request: (_, view, event) {
          if (!widget.active || visible[slot] != key) return;
          switch (event) {
            case ChangeMode():
              setState(
                () => _modes[key] = mode == PanelMode.special
                    ? PanelMode.defaultMode
                    : PanelMode.special,
              );
            case RetryRead():
              if (p.relationship != null) {
                unawaited(owner.loadRelated(force: true));
              } else {
                unawaited(owner.load(force: true));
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

  PanelView _project(PanelPlacementDef p, PanelMode mode, bool back) {
    final key = p.key;
    final form = key == 'form';
    final input = editor.inputs(p);
    final rows = switch (key) {
      'related' => owner.relatedRecords,
      'mapx' => owner.relatedMaps,
      'collection' => owner.records,
      _ => const <Map<String, dynamic>>[],
    };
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
      mode: mode,
      visit: owner.currentVisit,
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
      enabled: (event) => editor.enabled(p.events[event]!.action),
      conflicts: form ? owner.conflicts : const {},
      recovery: null,
      rows: rows,
      record: form
          ? input['draft'] as Map<String, dynamic>?
          : key == 'inspection'
          ? owner.selectedRecord
          : null,
      choices: form ? editor.choices : const {},
      permitted: (event) => event != 'back' || back,
    );
  }
}
