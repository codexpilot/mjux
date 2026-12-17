import 'package:jcore/jux.dart' as jux;
import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';

import '../control/related_source.dart';
import '../control/type_catalog_builder.dart';
import '../layout/bar_layout.dart';
import '../renderer/renderer.dart';
import '../renderer/renderer_registry.dart';
import '../workspace/dock_geometry.dart';
import '../workspace/workspace_host.dart';
import 'form_body.dart';
import 'panel_toolbar.dart';
import 'panel_top_bar.dart';

/// Renders one retained JCore surface. The form key belongs to this editor.
class RecordPanel extends StatefulWidget {
  const RecordPanel({
    super.key,
    required this.controller,
    required this.surface,
    required this.client,
    required this.host,
    required this.registry,
    required this.geometry,
    required this.confirmDiscard,
  });

  final jux.WorkspaceController controller;
  final jux.SurfaceController surface;
  final IWorkspaceData client;
  final WorkspaceHost host;
  final RendererRegistry registry;
  final DockGeometry geometry;
  final Future<bool> Function() confirmDiscard;

  @override
  State<RecordPanel> createState() => _RecordPanelState();
}

class _RecordPanelState extends State<RecordPanel> {
  final _form = GlobalKey<FormState>();
  jux.WorkspaceController get _owner => widget.controller;

  bool _permitted(String command) =>
      widget.host.destinationPermissions[_owner.activeDestination]?.contains(
        command,
      ) ??
      true;

  void _command(jux.SurfaceController surface, String command, {Object? id}) {
    if (!mounted || surface != _owner.active || !_permitted(command)) return;
    if (surface.isSaving && (command == 'back' || command == 'cancel')) return;
    if (command == 'save') {
      final invalid = _form.currentState?.validateGranularly();
      if (invalid == null) return;
      if (invalid.isNotEmpty) {
        for (final field in invalid) {
          BarLayout.reveal(field.context);
        }
        return;
      }
    }
    _owner.dispatch(
      surface,
      command,
      recordId: id,
      confirmDiscard: widget.confirmDiscard,
    );
  }

  @override
  Widget build(BuildContext context) {
    final surface = widget.surface;
    final destination = _owner.workspace.destinations.singleWhere(
      (d) => d.id == _owner.activeDestination,
    );
    final definition = _owner.surfaces[destination.viewKey]!;
    final geometry = widget.geometry;
    List<Rect> local(List<Rect> sections) => [
      for (final section in sections)
        section.shift(-geometry.surfaceBounds.topLeft),
    ];
    final content = widget.registry.render(
      RendererRole.surface,
      definition.uix.i,
      StateRenderer<jux.SurfaceController>(
        router: _owner.router,
        handle: surface.handle,
        interests: const {
          'snapshot',
          'activePanel',
          'selectedRecordId',
          'visitToken',
          'isLoading',
          'loadError',
          'isSaving',
          'saveError',
        },
        builder: (context, state) {
          final panel = _owner.panels[state.activePanel]!;
          final visit = state.currentVisit;
          final collection = panel.uix == jux.UIX.collectionPanel;
          final commands = panel.commands
              .where(
                (c) =>
                    _permitted(c.command) &&
                    (c.command != 'back' || _owner.canGoBack),
              )
              .toList();
          void run(String command) {
            if (state.currentVisit == visit && state.activePanel == panel.key) {
              _command(state, command);
            }
          }

          // Content may need horizontal scrolling to honor a declared minimum.
          // Keep the interactive rows fixed in the protected viewport.
          Widget body = BarLayout.active(
            bar:
                WorkspaceBars.maybeOf(context)?.panelBar(panel.bar) ??
                panel.bar,
            child: _body(state, panel),
          );
          if (definition.bar case final bar?) {
            body = BarLayout.active(bar: bar, child: body);
          }
          final active = PopScope(
            canPop: !_owner.canGoBack,
            onPopInvokedWithResult: (popped, _) {
              if (!popped &&
                  Scaffold.maybeOf(context)?.isDrawerOpen != true &&
                  Scaffold.maybeOf(context)?.isEndDrawerOpen != true) {
                run('back');
              }
            },
            child: widget.registry.render(
              RendererRole.panel,
              panel.uix.i,
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PanelTopBar(
                    title: panel.title,
                    height: geometry.titleBarHeight,
                    fontSize: geometry.titleFontSize,
                    sections: local(geometry.titleUsableSections),
                    trailingAction: PanelTopBarAction.close,
                    closeTooltip: 'Close surface',
                    onTrailingAction: () {
                      if (state == _owner.active &&
                          state.currentVisit == visit) {
                        _owner.close(widget.confirmDiscard);
                      }
                    },
                  ),
                  StateRenderer<jux.SurfaceController>(
                    router: _owner.router,
                    handle: state.handle,
                    visit: visit,
                    interests: const {'hasChanges', 'isSaving'},
                    builder: (context, current) => PanelToolbar(
                      height: geometry.toolbarHeight,
                      sections: local(geometry.toolbarUsableSections),
                      commands: commands,
                      onCommand: run,
                      showBack:
                          _owner.canGoBack &&
                          _permitted('back') &&
                          !commands.any((c) => c.command == 'back'),
                      onBack: () => run('back'),
                      isEnabled: (command) => switch (command) {
                        'save' =>
                          !current.isSaving &&
                              current.hasChanges &&
                              FormBody.canSave(panel, current.draftRecord!),
                        'back' || 'cancel' => !current.isSaving,
                        _ => true,
                      },
                    ),
                  ),
                  if (state.isLoading || state.isSaving)
                    const LinearProgressIndicator(),
                  if (state.saveError ?? state.refreshWarning case final error?)
                    Text(error),
                  if (collection && state.loadError != null)
                    ListTile(
                      title: Text(state.loadError!),
                      trailing: TextButton(
                        onPressed: () => run('refresh'),
                        child: const Text('Retry'),
                      ),
                    ),
                  Expanded(
                    child: KeyedSubtree(
                      key: PageStorageKey((state.handle, panel.key, visit)),
                      child: body,
                    ),
                  ),
                ],
              ),
            ),
          );
          // Keep the editor mounted when the keyboard opens. The panel only
          // scrolls as a whole when its rows and one body target cannot fit.
          return Padding(
            padding: geometry.panelInsets,
            child: SingleChildScrollView(
              primary: false,
              child: SizedBox(
                height: geometry.panelContentHeight,
                child: active,
              ),
            ),
          );
        },
      ),
    );
    return content;
  }

  Widget _body(jux.SurfaceController state, jux.PanelDef panel) {
    final registry = widget.registry;
    if (panel.uix == jux.UIX.collectionPanel) {
      final rows = state.records;
      if (rows.isEmpty && !state.isLoading && state.loadError == null) {
        return const Center(child: Text('No records'));
      }
      return ListView.builder(
        padding: const EdgeInsets.only(bottom: 88),
        itemCount: rows.length,
        itemBuilder: (context, index) {
          final row = rows[index];
          return ListTile(
            key: ValueKey(row['i']),
            title: registry.render(
              RendererRole.control,
              'display',
              Text('${row['n'] ?? row['name'] ?? row['i']}'),
            ),
            subtitle: Text('${row['i']}'),
            onTap: () => _command(state, 'select_row', id: row['i']),
          );
        },
      );
    }
    if (panel.uix == jux.UIX.inspectionPanel) {
      final row = state.selectedRecord;
      if (row == null) return const Center(child: Text('No record selected'));
      return ListView(
        padding: const EdgeInsets.only(bottom: 88),
        children: [
          BarLayout(
            children: [
              for (final field in panel.fields)
                BarItem(
                  bar: field.bar,
                  child: ListTile(
                    key: ValueKey(field.key),
                    title: Text(field.label),
                    subtitle: registry.render(
                      RendererRole.control,
                      field.control,
                      (field.key == 'mtx' || field.key == 'ttx') &&
                              row[field.key] != null
                          ? _TypeLabel(
                              client: widget.client,
                              group: field.key == 'mtx' ? 6 : 4,
                              id: row[field.key].toString(),
                            )
                          : Text(row[field.key]?.toString() ?? ''),
                    ),
                  ),
                ),
            ],
          ),
          for (final source in panel.auxiliarySources)
            RelatedSourceSection(
              key: ValueKey(source.key),
              loadLabels: widget.client.resolveRelatedLabels,
              record: row,
              source: source,
              channelId: widget.host.session.channelId,
            ),
        ],
      );
    }
    final visit = state.currentVisit!;
    return Form(
      key: _form,
      child: FormBody(
        key: ValueKey(visit),
        registry: registry,
        panel: panel,
        record: state.draftRecord!,
        client: widget.client,
        bindField: (code, build) => StateRenderer<jux.SurfaceController>(
          router: _owner.router,
          handle: state.handle,
          visit: visit,
          interests: {'field.$code'},
          builder: (context, current) => current.currentVisit == visit
              ? build(current.draftRecord!)
              : const SizedBox.shrink(),
        ),
        channelId: widget.host.session.channelId,
        onChanged: (code, value) =>
            _owner.updateField(state, visit, code, value),
      ),
    );
  }
}

class _TypeLabel extends StatelessWidget {
  const _TypeLabel({
    required this.client,
    required this.id,
    required this.group,
  });

  final ITypeSource client;
  final String id;
  final int group;

  @override
  Widget build(BuildContext context) => TypeCatalogBuilder(
    source: client,
    group: group,
    placeholder: (retry) => retry == null
        ? Text(id)
        : TextButton(onPressed: retry, child: Text('$id · Retry')),
    builder: (types) {
      final type = types.where((e) => e.id.toString() == id).firstOrNull;
      return Text(type == null ? id : '${type.name} ($id)');
    },
  );
}
