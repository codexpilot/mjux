import 'package:jcore/jux.dart' as jux;
import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';

import '../control/related_source.dart';
import '../renderer/abstract_renderer.dart';
import '../renderer/renderer_registry.dart';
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
    required this.offsets,
    required this.confirmDiscard,
  });

  final jux.RecordWorkspaceController controller;
  final jux.SurfaceController surface;
  final MetaXDataSource client;
  final WorkspaceHost host;
  final RendererRegistry registry;
  final EdgeInsets offsets;
  final Future<bool> Function() confirmDiscard;

  @override
  State<RecordPanel> createState() => _RecordPanelState();
}

class _RecordPanelState extends State<RecordPanel> {
  final _form = GlobalKey<FormState>();
  jux.RecordWorkspaceController get _owner => widget.controller;

  bool _permitted(String command) =>
      widget.host.destinationPermissions[_owner.activeDestination]?.contains(
        command,
      ) ??
      true;

  void _command(jux.SurfaceController surface, String command, {Object? id}) {
    if (!mounted || surface != _owner.active || !_permitted(command)) return;
    if (surface.isSaving && (command == 'back' || command == 'cancel')) return;
    if (command == 'save' && _form.currentState?.validate() != true) return;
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
    return widget.registry.render(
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

          return PopScope(
            canPop: !_owner.canGoBack,
            onPopInvokedWithResult: (popped, _) {
              if (!popped && Scaffold.maybeOf(context)?.isDrawerOpen != true) {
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
                    cornerOffsets:
                        widget.offsets +
                        const EdgeInsets.symmetric(horizontal: 12),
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
                              MetaXFormBody.canSave(
                                panel,
                                current.draftRecord!,
                              ),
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
                      child: _body(state, panel),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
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
          for (final field in panel.fields)
            ListTile(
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
          for (final source in panel.auxiliarySources)
            RelatedSourceSection(
              key: ValueKey(source.key),
              client: widget.client,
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
      child: MetaXFormBody(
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

class _TypeLabel extends StatefulWidget {
  const _TypeLabel({
    required this.client,
    required this.id,
    required this.group,
  });
  final MetaXDataSource client;
  final String id;
  final int group;
  @override
  State<_TypeLabel> createState() => _TypeLabelState();
}

class _TypeLabelState extends State<_TypeLabel> {
  late Future<List<TypeXEntry>> _types = widget.client.getTypeXCatalog(
    group: widget.group,
  );
  @override
  void didUpdateWidget(_TypeLabel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.group != widget.group || oldWidget.client != widget.client) {
      _types = widget.client.getTypeXCatalog(group: widget.group);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<TypeXEntry>>(
    future: _types,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return TextButton(
          onPressed: () => setState(
            () => _types = widget.client.getTypeXCatalog(group: widget.group),
          ),
          child: Text('${widget.id} · Retry'),
        );
      }
      final type = snapshot.data
          ?.where((e) => e.id.toString() == widget.id)
          .firstOrNull;
      return Text(type == null ? widget.id : '${type.name} (${widget.id})');
    },
  );
}
