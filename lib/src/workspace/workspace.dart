import 'package:jcore/jux.dart' as jux;
import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';

import '../panel/record_panel.dart';
import '../renderer/renderer.dart';
import '../renderer/renderer_registry.dart';
import '_distribute_items_helper.dart';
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

  Widget _account() => IconButton(
    tooltip: 'Account',
    style: IconButton.styleFrom(
      minimumSize: Size.square(
        minimumWorkspaceTarget(Theme.of(context).platform),
      ),
      visualDensity: VisualDensity.standard,
    ),
    icon: const Icon(Icons.account_circle),
    onPressed: () => _scaffold.currentState?.openEndDrawer(),
  );

  Widget _accountDrawer() => Drawer(
    child: SafeArea(
      child: ListView(
        children: [
          const DrawerHeader(
            decoration: BoxDecoration(color: Colors.transparent),
            child: Text('Account'),
          ),
          if (_host.onChangeDomain != null)
            ListTile(
              leading: const Icon(Icons.domain),
              title: const Text('Change domain'),
              onTap: () {
                _scaffold.currentState?.closeEndDrawer();
                _host.onChangeDomain?.call();
              },
            ),
          ListTile(
            leading: const Icon(Icons.password),
            title: const Text('Change password'),
            onTap: () {
              _scaffold.currentState?.closeEndDrawer();
              _host.onRequestChangePassword();
            },
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Sign out'),
            onTap: () {
              _scaffold.currentState?.closeEndDrawer();
              _host.onRequestSignOut(() => _owner.hasChanges);
            },
          ),
        ],
      ),
    ),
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
        endDrawer: _accountDrawer(),
        body: PageStorage(
          bucket: _storage,
          child: AdaptiveWorkspaceRenderer(
            bar: owner.workspace.bar,
            loadLayoutDefaults: _host.loadLayoutDefaults,
            accountButton: _account(),
            onNavigationPressed: () => _scaffold.currentState?.openDrawer(),
            onGlobalActionsPressed: _actions,
            layout: (geometry, _, settings, _, _) {
              _settings = settings;
              final surface = geometry.surfaceBounds;
              return Stack(
                children: [
                  Positioned.fromRect(
                    rect: surface,
                    child: active == null
                        ? const Center(child: Text('Select a destination'))
                        : RecordPanel(
                            key: ObjectKey(active),
                            controller: owner,
                            surface: active,
                            client: widget.client,
                            host: _host,
                            registry: widget.registry,
                            geometry: geometry,
                            confirmDiscard: _confirm,
                          ),
                  ),
                  if (geometry.resolvedPlacement != DockPlacement.hiddenDrawer)
                    Positioned.fromRect(
                      rect: geometry.dockBounds,
                      child: ColoredBox(
                        color: Theme.of(context).colorScheme.surface,
                        child: _dock(geometry),
                      ),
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

    final gaps = geometry.dockUsableSections
        .map((section) => section.shift(-geometry.dockBounds.topLeft))
        .toList();
    if (gaps.isEmpty || items.isEmpty) return const SizedBox.shrink();

    // Preserve native rail selection and scrolling for one continuous lane.
    if (placement.isSide && gaps.length == 1 && items.length >= 2) {
      // Material 3 adds 6 dp above and below each unlabelled icon. The
      // native 32 dp indicator alone leaves only a 44 dp hit region.
      const railSpacing = 12.0;
      return Stack(
        children: [
          Positioned.fromRect(
            rect: gaps.single,
            // Dock geometry has already accounted for the window's insets.
            // NavigationRail applies its own SafeArea, so clear the consumed
            // padding here to keep destination targets inside the dock.
            child: MediaQuery.removePadding(
              context: context,
              removeLeft: true,
              removeTop: true,
              removeRight: true,
              removeBottom: true,
              child: NavigationRail(
                minWidth: geometry.dockWidth,
                scrollable: true,
                labelType: NavigationRailLabelType.none,
                selectedIndex: index < 0 ? null : index,
                onDestinationSelected: (i) => _activate(items[i].id),
                destinations: [
                  for (final item in items)
                    NavigationRailDestination(
                      icon: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: geometry.targetExtent - railSpacing,
                        ),
                        child: Center(heightFactor: 1, child: icon(item)),
                      ),
                      label: Text(item.label),
                    ),
                ],
              ),
            ),
          ),
        ],
      );
    }
    return Stack(
      children: distributeItemsAcrossSections(
        buttons: [
          for (final item in items)
            IconButton(
              isSelected: item.id == _owner.activeDestination,
              icon: icon(item),
              onPressed: () => _activate(item.id),
            ),
        ],
        sections: gaps,
        isHorizontal: placement.isHorizontal,
        extent: geometry.targetExtent,
        direction: Directionality.of(context),
      ),
    );
  }
}
