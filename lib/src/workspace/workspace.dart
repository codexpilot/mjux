import 'package:jcore/jux.dart' as jux;
import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';

import '../panel/record_panel.dart';
import '../renderer/renderer.dart';
import '../renderer/renderer_registry.dart';
import 'adaptive_workspace_renderer.dart';
import 'dock_geometry.dart';
import 'dock_placement.dart';
import 'workspace_host.dart';

Future<bool> confirmDiscard(
  BuildContext context, {
  bool signingOut = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Unsaved changes'),
        content: Text(
          signingOut
              ? 'Sign out and discard all unsaved changes?'
              : 'Discard your changes?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(signingOut ? 'Sign out' : 'Discard'),
          ),
        ],
      ),
    ) ??
    false;

/// One live panel. A dock change moves its bounds without replacing the editor.
class Workspace extends StatefulWidget {
  const Workspace({
    super.key,
    required this.controller,
    required this.client,
    required this.host,
    this.registry = const RendererRegistry.defaults(),
  });
  final jux.WorkspaceController controller;
  final IWorkspaceData client;
  final WorkspaceHost host;
  final RendererRegistry registry;
  int get channelId => host.session.channelId;

  @override
  State<Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<Workspace> {
  final _scaffold = GlobalKey<ScaffoldState>();
  final _storage = PageStorageBucket();
  VoidCallback? _settings;
  jux.WorkspaceController get _owner => widget.controller;
  WorkspaceHost get _host => widget.host;
  List<jux.DestinationDef> get _destinations => _owner.workspace.destinations
      .where((d) => _host.authorizedDestinationIds.contains(d.id))
      .toList();

  Future<bool> _confirm() =>
      _host.confirmDiscardChanges?.call(context) ?? confirmDiscard(context);

  void _activate(String id) {
    if (_host.authorizedDestinationIds.contains(id)) _owner.activate(id);
  }

  jux.ActionContext _actionsContext() => jux.ActionContext(
    activeDestinationId: _owner.activeDestination,
    activePanelKey: _owner.active?.activePanel,
    selectedRecord: _owner.active?.selectedRecord,
  );

  Future<void> _actions() async {
    final target = _actionsContext();
    final actions = _host.enabledGlobalActions;
    final selected = await showModalBottomSheet<WorkspaceAction>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            if (actions.isEmpty)
              const ListTile(title: Text('No available actions')),
            for (final action in actions)
              ListTile(
                title: Text(action.label),
                leading: Icon(action.icon),
                enabled: action.isEnabled?.call(target) ?? true,
                onTap: () => Navigator.pop(context, action),
              ),
          ],
        ),
      ),
    );
    if (!mounted ||
        selected == null ||
        !_host.enabledGlobalActions.contains(selected)) {
      return;
    }
    final current = _actionsContext();
    if (current.activeDestinationId == target.activeDestinationId &&
        current.activePanelKey == target.activePanelKey &&
        current.selectedRecord?['i'] == target.selectedRecord?['i'] &&
        (selected.isEnabled?.call(current) ?? true)) {
      await selected.onExecute(context, current);
    }
  }

  Widget _account() => PopupMenuButton<String>(
    tooltip: 'Account',
    icon: const Icon(Icons.account_circle),
    onSelected: (id) {
      if (id == 'domain') {
        _host.onChangeDomain?.call();
      } else if (id == 'password') {
        _host.onRequestChangePassword();
      } else if (id == 'signOut') {
        _host.onRequestSignOut(() => _owner.hasChanges);
      }
    },
    itemBuilder: (_) => [
      if (_host.onChangeDomain != null)
        const PopupMenuItem(value: 'domain', child: Text('Change domain')),
      const PopupMenuItem(value: 'password', child: Text('Change password')),
      const PopupMenuItem(value: 'signOut', child: Text('Sign out')),
    ],
  );

  Widget _drawer() => Drawer(
    child: SafeArea(
      child: ListView(
        children: [
          ListTile(title: Text(_owner.workspace.title)),
          for (final destination in _destinations)
            ListTile(
              title: Text(destination.label),
              selected: destination.id == _owner.activeDestination,
              onTap: () {
                _scaffold.currentState?.closeDrawer();
                _activate(destination.id);
              },
            ),
          const Divider(),
          ListTile(
            title: const Text('Dock settings'),
            leading: const Icon(Icons.settings),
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
  Widget build(BuildContext context) => StateRenderer<jux.WorkspaceController>(
    router: _owner.router,
    handle: _owner.handle,
    builder: (context, owner) {
      final active = owner.active;
      return Scaffold(
        key: _scaffold,
        resizeToAvoidBottomInset: false,
        drawer: _drawer(),
        body: PageStorage(
          bucket: _storage,
          child: AdaptiveWorkspaceRenderer(
            bar: owner.workspace.bar,
            accountButton: _account(),
            onNavigationPressed: () => _scaffold.currentState?.openDrawer(),
            onGlobalActionsPressed: _actions,
            layout: (geometry, size, settings) {
              _settings = settings;
              final inset = MediaQuery.viewInsetsOf(context).bottom;
              final surface = geometry.surfaceBounds;
              return Stack(
                children: [
                  Positioned.fromRect(
                    rect: Rect.fromLTRB(
                      surface.left,
                      surface.top,
                      surface.right,
                      (surface.bottom - inset).clamp(
                        surface.top,
                        surface.bottom,
                      ),
                    ),
                    child: active == null
                        ? const Center(child: Text('Select a destination'))
                        : RecordPanel(
                            key: ObjectKey(active),
                            controller: owner,
                            surface: active,
                            client: widget.client,
                            host: _host,
                            registry: widget.registry,
                            offsets: geometry.cornerReservations,
                            confirmDiscard: _confirm,
                          ),
                  ),
                  if (geometry.resolvedPlacement != DockPlacement.hiddenDrawer)
                    Positioned.fromRect(
                      rect: geometry.getDockBounds(
                        size,
                        MediaQuery.paddingOf(context),
                      ),
                      child: _dock(geometry),
                    ),
                ],
              );
            },
          ),
        ),
      );
    },
  );

  Widget _dock(DockGeometry geometry) {
    final placement = geometry.resolvedPlacement;
    final primary = _owner.workspace.primaryDestinations;
    final items = _destinations
        .where((d) => primary == null || primary.contains(d.id))
        .toList();
    final index = items.indexWhere((d) => d.id == _owner.activeDestination);
    Widget icon(jux.DestinationDef item) => Tooltip(
      message: item.label,
      child: Icon(switch (items.indexOf(item)) {
        0 => Icons.dataset_outlined,
        1 => Icons.copy,
        _ => Icons.table_chart_outlined,
      }),
    );
    if (placement == DockPlacement.bottomBar || items.length < 2) {
      final buttons = [
        for (final item in items)
          IconButton(
            isSelected: item.id == _owner.activeDestination,
            icon: icon(item),
            onPressed: () => _activate(item.id),
          ),
      ];
      if (placement.isSide) {
        return Padding(
          padding: const EdgeInsets.only(top: kPanelBarHeight),
          child: SingleChildScrollView(
            primary: false,
            child: Column(children: buttons),
          ),
        );
      }
      return LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          primary: false,
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: box.maxWidth),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: buttons,
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: kPanelBarHeight),
      child: NavigationRail(
        minWidth: geometry.dockWidth,
        scrollable: true,
        labelType: NavigationRailLabelType.none,
        selectedIndex: index < 0 ? null : index,
        onDestinationSelected: (i) => _activate(items[i].id),
        destinations: [
          for (final item in items)
            NavigationRailDestination(
              icon: icon(item),
              label: Text(item.label),
            ),
        ],
      ),
    );
  }
}
