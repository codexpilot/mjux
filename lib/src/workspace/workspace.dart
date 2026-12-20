import '../localization/ux_binding.dart';
import '../localization/jux_localization_scope.dart';

import 'dart:math' as math;

import 'package:jcore/jux.dart' as jux;
import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';

import '../layout/bar_layout.dart';
import '../localization/message_resolver.dart';
import '../panel/record_panel.dart';
import '../renderer/renderer.dart';
import '../renderer/renderer_registry.dart';
import '_distribute_items_helper.dart';
import 'adaptive_workspace_renderer.dart';
import 'dock_geometry.dart';
import 'dock_placement.dart';
import 'workspace_host.dart';
import 'workspace_layout_defaults.dart';
import 'workspace_size_class.dart';

Future<bool> confirmDiscard(
  BuildContext context, {
  bool signingOut = false,
}) async {
  return await showDialog<bool>(
        context: context,
        builder: (context) {
          final titleMsg = resolveSharedMessage(
            context,
            'workspace.unsavedChanges',
            fallback: 'Unsaved changes',
          );
          final contentMsg = signingOut
              ? resolveSharedMessage(
                  context,
                  'workspace.confirmSignOutDiscard',
                  fallback: 'Sign out and discard all unsaved changes?',
                )
              : resolveSharedMessage(
                  context,
                  'workspace.confirmDiscardChanges',
                  fallback: 'Discard your changes?',
                );
          final cancelMsg = resolveSharedMessage(
            context,
            'command.cancel',
            fallback: 'Cancel',
          );
          final actionMsg = signingOut
              ? resolveSharedMessage(
                  context,
                  'workspace.signOut',
                  fallback: resolveSharedMessage(
                    context,
                    'workspace.signOut',
                    fallback: 'Sign out',
                  ),
                )
              : resolveSharedMessage(
                  context,
                  'workspace.discard',
                  fallback: 'Discard',
                );

          return AlertDialog(
            title: Text(titleMsg),
            content: Text(contentMsg),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(cancelMsg),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(actionMsg),
              ),
            ],
          );
        },
      ) ??
      false;
}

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

  jux.UxTargetPath get _path => jux.UxTargetPath.build([
    JuxLocalizationScope.of(context).appKey,
    _owner.workspace.key,
  ]);
  ResolvedText _destination(jux.DestinationDef d) =>
      resolveText(context, d.textReference(_owner.workspace.key));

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
              ListTile(
                title: Text(
                  resolveSharedMessage(context, 'workspace.noActions'),
                ),
              ),
            for (final action in actions)
              UxNativeControl(
                target: _path.append(['action', action.actionId]),
                child: ListTile(
                  title: Text(
                    resolveName(
                      context,
                      jux.UxTextReference.action(
                        _owner.workspace.key,
                        action.actionId,
                        action.label,
                      ),
                    ),
                  ),
                  leading: Icon(action.icon),
                  enabled: action.isEnabled?.call(target) ?? true,
                  onTap: () => Navigator.pop(context, action),
                ),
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

  Widget _account() => UxNativeControl(
    target: _path.append(['account']),
    child: IconButton(
      tooltip: resolveSharedMessage(
        context,
        'workspace.account',
        fallback: 'Account',
      ),
      style: IconButton.styleFrom(
        minimumSize: Size.square(
          minimumWorkspaceTarget(Theme.of(context).platform),
        ),
        visualDensity: VisualDensity.standard,
      ),
      icon: const Icon(Icons.account_circle),
      onPressed: () => _scaffold.currentState?.openEndDrawer(),
    ),
  );

  Widget _accountDrawer() => Drawer(
    child: SafeArea(
      child: ListView(
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(color: Colors.transparent),
            child: Text(
              resolveSharedMessage(
                context,
                'workspace.account',
                fallback: 'Account',
              ),
            ),
          ),
          if (_host.onChangeDomain != null)
            UxNativeControl(
              target: _path.append(['menu', 'domain']),
              child: ListTile(
                leading: const Icon(Icons.domain),
                title: Text(
                  resolveSharedMessage(
                    context,
                    'workspace.domain',
                    fallback: 'Change domain',
                  ),
                ),
                onTap: () {
                  _scaffold.currentState?.closeEndDrawer();
                  _host.onChangeDomain?.call();
                },
              ),
            ),
          UxNativeControl(
            target: _path.append(['menu', 'password']),
            child: ListTile(
              leading: const Icon(Icons.password),
              title: Text(
                resolveSharedMessage(
                  context,
                  'password.change',
                  fallback: 'Change password',
                ),
              ),
              onTap: () {
                _scaffold.currentState?.closeEndDrawer();
                _host.onRequestChangePassword();
              },
            ),
          ),
          UxNativeControl(
            target: _path.append(['menu', 'signOut']),
            child: ListTile(
              leading: const Icon(Icons.logout),
              title: Text(
                resolveSharedMessage(
                  context,
                  'workspace.signOut',
                  fallback: 'Sign out',
                ),
              ),
              onTap: () {
                _scaffold.currentState?.closeEndDrawer();
                _host.onRequestSignOut(() => _owner.hasChanges);
              },
            ),
          ),
        ],
      ),
    ),
  );

  (EditableTextState, TextSelection)? _editorBeforeMenu;

  // Desktop taps outside a text field can release focus before onPressed.
  // Capture only the editor in this workspace, before the drawer takes focus.
  Widget _rememberEditor(Widget body) {
    if (_host.onWorkspaceSettings == null) return body;
    return Listener(
      onPointerDown: (_) {
        final source = FocusManager.instance.primaryFocus?.context;
        final editor = source?.findAncestorStateOfType<EditableTextState>();
        _editorBeforeMenu =
            editor != null &&
                source?.findAncestorStateOfType<_WorkspaceState>() == this
            ? (editor, editor.widget.controller.selection)
            : null;
      },
      child: body,
    );
  }

  Future<void> _showSettings() async {
    _scaffold.currentState?.closeDrawer();
    final open = _host.onWorkspaceSettings;
    if (open == null) {
      _settings?.call();
      return;
    }
    final previous = _editorBeforeMenu;
    _editorBeforeMenu = null;
    final surface = _owner.active;
    final visit = surface?.currentVisit;
    await open();
    if (previous == null) return;
    final (editor, selection) = previous;
    bool sameEditor() =>
        mounted &&
        editor.mounted &&
        _owner.active == surface &&
        surface?.currentVisit == visit;
    if (!sameEditor()) return;
    if (!editor.widget.focusNode.hasFocus) editor.requestKeyboard();
    // Desktop focus restoration can select the entire line. Restore just
    // the selection after focus settles, without replacing the draft.
    await WidgetsBinding.instance.endOfFrame;
    if (!sameEditor() || !editor.widget.focusNode.hasFocus) return;
    final controller = editor.widget.controller;
    if (selection.isValid &&
        selection.end <= controller.text.length &&
        controller.selection != selection) {
      controller.selection = selection;
    }
  }

  Widget _drawer() => Drawer(
    child: SafeArea(
      child: ListView(
        children: [
          ListTile(
            title: Text(resolveName(context, _owner.workspace.textReference())),
          ),
          for (final destination in _destinations)
            UxNativeControl(
              target: _path.append(['menu', 'destination', destination.id]),
              text: _destination(destination),
              child: ListTile(
                title: Text(_destination(destination).name),
                selected: destination.id == _owner.activeDestination,
                onTap: () {
                  _scaffold.currentState?.closeDrawer();
                  _activate(destination.id);
                },
              ),
            ),
          const Divider(),
          UxNativeControl(
            target: _path.append(['menu', 'settings']),
            child: ListTile(
              title: Text(
                _host.onWorkspaceSettings == null
                    ? resolveSharedMessage(
                        context,
                        'workspace.dockSettings',
                        fallback: 'Dock settings',
                      )
                    : resolveSharedMessage(
                        context,
                        'workspace.settings',
                        fallback: 'Workspace settings',
                      ),
              ),
              leading: const Icon(Icons.settings),
              onTap: _showSettings,
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => UxBindingScope(
    binding: UxBinding(
      target: _path,
      textRef: _owner.workspace.textReference(),
    ),
    child: _workspace(),
  );

  Widget _workspace() => StateRenderer<jux.WorkspaceController>(
    router: _owner.router,
    handle: _owner.handle,
    builder: (context, owner) {
      final active = owner.active;
      return Scaffold(
        key: _scaffold,
        resizeToAvoidBottomInset: false,
        drawer: _drawer(),
        endDrawer: _accountDrawer(),
        body: _rememberEditor(
          PageStorage(
            bucket: _storage,
            child: AdaptiveWorkspaceRenderer(
              bar: owner.workspace.bar,
              loadLayoutDefaults: _host.loadLayoutDefaults,
              layoutPreferences: _host.layoutPreferences,
              preferenceController: _host.preferenceController,
              accountButton: _account(),
              onNavigationPressed: () => _scaffold.currentState?.openDrawer(),
              onGlobalActionsPressed: _actions,
              layout: (geometry, size, settings, _, _) {
                _settings = settings;
                final surface = geometry.surfaceBounds;
                return Stack(
                  children: [
                    Positioned.fromRect(
                      rect: surface,
                      child: active == null
                          ? Center(
                              child: Text(
                                resolveSharedMessage(
                                  context,
                                  'workspace.choose',
                                  fallback: 'Select a destination',
                                ),
                              ),
                            )
                          : RecordPanel(
                              key: ObjectKey(active),
                              controller: owner,
                              surface: active,
                              client: widget.client,
                              host: _host,
                              registry: widget.registry,
                              geometry: geometry,
                              sizeClass: WorkspaceSizeClass.fromWidth(
                                size.width,
                              ),
                              confirmDiscard: _confirm,
                            ),
                    ),
                    if (geometry.resolvedPlacement !=
                        DockPlacement.hiddenDrawer)
                      Positioned.fromRect(
                        rect: geometry.dockBounds,
                        child: ColoredBox(
                          color: Theme.of(context).colorScheme.surface,
                          child: Builder(
                            builder: (context) {
                              final requested = WorkspaceBars.maybeOf(context)!
                                  .requested;
                              final dock = _dock(context, geometry, requested);
                              if (requested.primaryMenu.visible) return dock;
                              // Keep drawer-only destinations and settings reachable.
                              void openMenu() =>
                                  _scaffold.currentState?.openDrawer();
                              return GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onLongPress: openMenu,
                                onSecondaryTap: openMenu,
                                child: dock,
                              );
                            },
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      );
    },
  );

  Widget _dock(
    BuildContext context,
    DockGeometry geometry,
    WorkspaceLayoutDefaults requested,
  ) {
    final placement = geometry.resolvedPlacement;
    final fixed = requested.itemPolicy == DockItemPolicy.fixedCount;
    final primary = _owner.workspace.primaryDestinations;
    final destinations = _destinations;
    final eligible =
        requested.itemPolicy == DockItemPolicy.unlimitedScrolling ||
            primary == null
        ? destinations
        : destinations.where((d) => primary.contains(d.id));
    final gaps = geometry.dockUsableSections
        .map((section) => section.shift(-geometry.dockBounds.topLeft))
        .toList();
    final capacity = gaps.fold<int>(
      0,
      (total, gap) =>
          total +
          ((placement.isSide ? gap.height : gap.width) / geometry.targetExtent)
              .floor(),
    );
    final items = fixed
        ? eligible.take(math.min(requested.fixedItemCount, capacity)).toList()
        : eligible.toList();
    final offset = requested.itemPolicy == null && requested.itemOffsetDp == 0
        ? null
        : requested.itemOffsetDp;
    final index = items.indexWhere((d) => d.id == _owner.activeDestination);
    Widget icon(jux.DestinationDef item) => UxAction(
      target: _path.append(['destination', item.id]),
      text: _destination(item),
      selected: item.id == _owner.activeDestination,
      onTap: () => _activate(item.id),
      child: Tooltip(
        message: _destination(item).tooltip ?? _destination(item).name,
        child: Icon(switch (items.indexOf(item)) {
          0 => Icons.dataset_outlined,
          1 => Icons.copy,
          _ => Icons.table_chart_outlined,
        }),
      ),
    );

    if (gaps.isEmpty || items.isEmpty) return const SizedBox.shrink();

    // Preserve native rail selection and scrolling for one continuous lane.
    // Material reserves 8 dp above the group. Use the exact-fit strip if
    // this extra spacer would make a fixed-count destination scroll.
    const railTop = 8.0;
    final free =
        gaps.first.height - railTop - items.length * geometry.targetExtent;
    if (placement.isSide &&
        gaps.length == 1 &&
        items.length >= 2 &&
        (!fixed || free >= 0)) {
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
                scrollable: !fixed,
                groupAlignment: offset == null
                    ? null
                    : dockGroupAlignment(free, offset),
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
                      label: Text(_destination(item).name),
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
        itemOffsetDp: offset,
        isHorizontal: placement.isHorizontal,
        extent: geometry.targetExtent,
        direction: Directionality.of(context),
      ),
    );
  }
}
