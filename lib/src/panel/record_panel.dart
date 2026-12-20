import '../localization/message_resolver.dart';
import '../localization/ux_binding.dart';
import '../localization/jux_localization_scope.dart';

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
import '../workspace/workspace_size_class.dart';
import 'collection_view_body.dart';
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
    required this.sizeClass,
    required this.confirmDiscard,
  });

  final jux.WorkspaceController controller;
  final jux.SurfaceController surface;
  final IWorkspaceData client;
  final WorkspaceHost host;
  final RendererRegistry registry;
  final DockGeometry geometry;
  final int sizeClass;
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

  void _command(
    jux.SurfaceController surface,
    String command, {
    Object? id,
    bool fromCollection = false,
  }) {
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
    if (fromCollection) {
      _owner.dispatchFromCollection(
        surface,
        command,
        recordId: id,
        confirmDiscard: widget.confirmDiscard,
      );
    } else {
      _owner.dispatch(
        surface,
        command,
        recordId: id,
        confirmDiscard: widget.confirmDiscard,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final surface = widget.surface;
    final destination = _owner.workspace.destinations.singleWhere(
      (d) => d.id == _owner.activeDestination,
    );
    final definition = _owner.surfaces[destination.viewKey]!;
    final geometry = widget.geometry;
    final surfaceBinding = UxBinding(
      target: _owner.workspace.surfacePath(
        JuxLocalizationScope.of(context).appKey,
        destination,
      ),
      textRef: definition.textReference(),
    );
    UxBinding placement(jux.PanelDef panel, bool related) => surfaceBinding
        .child([if (related) 'related', panel.key], panel.textReference());

    return widget.registry.render(
      RendererRole.surface,
      definition.uix.i,
      StateRenderer<jux.SurfaceController>(
        router: _owner.router,
        handle: surface.handle,
        interests: {
          'snapshot',
          'activePanel',
          'selectedRecordId',
          'visitToken',
          'isLoading',
          'loadError',
          'isSaving',
          'saveError',
          'relatedRecords',
          'relatedMaps',
          'relatedLoading',
          'relatedError',
          'relatedTableError',
          'relatedMapError',
          'selectedRelatedId',
          'selectedRelatedTableId',
          'selectedRelatedMapId',
          'relatedGroup',
          'activePlacement',
        },
        builder: (context, state) {
          final panel = _owner.panels[state.activePanel]!;
          final visit = state.currentVisit;
          final collectionKey = definition.panels?.mobile.startingPanel;
          final collection = _owner.panels[collectionKey];
          final related = _owner.panels[definition.panels?.desktop.right];
          final itemKey = definition.panels?.mobile.transitions['select_row'];
          final slots = definition.panels?.desktop;
          final hasRelatedBinding =
              slots?.relatedQueryId != null ||
              slots?.relatedTableQueryId != null ||
              slots?.relatedMapQueryId != null;
          final collectionFirst = slots?.left == collectionKey;
          final hasListDetailSlots = collectionFirst
              ? slots?.center == itemKey
              : slots?.left == itemKey && slots?.center == collectionKey;
          final supported =
              Theme.of(context).platform == TargetPlatform.macOS &&
              collection != null &&
              hasListDetailSlots &&
              collection.uix == jux.UIX.collectionPanel &&
              panel.dataSchemaRef == collection.dataSchemaRef &&
              (panel.uix == jux.UIX.inspectionPanel ||
                  panel.uix == jux.UIX.formPanel) &&
              panel.key != collection.key;
          final workspace = WorkspaceBars.maybeOf(context);
          final contentWidth =
              geometry.surfaceBounds.width - geometry.panelInsets.horizontal;
          final collectionBar = collection == null
              ? null
              : (workspace?.panelBar(collection.bar) ?? collection.bar);
          final activeBar = workspace?.panelBar(panel.bar) ?? panel.bar;
          final itemAndCollectionFit =
              supported &&
              widget.sizeClass >= WorkspaceSizeClass.medium &&
              contentWidth >=
                  jux.BarDimensions(collectionBar!).minimumExtentDp
                          .toNum()
                          .toDouble() +
                      jux.BarDimensions(activeBar).minimumExtentDp
                          .toNum()
                          .toDouble();
          final relatedBar = related == null
              ? null
              : (workspace?.panelBar(related.bar) ?? related.bar);
          final canShowThree =
              itemAndCollectionFit &&
              related != null &&
              hasRelatedBinding &&
              related.uix == jux.UIX.collectionPanel &&
              state.canOpenRelated &&
              widget.sizeClass == WorkspaceSizeClass.ultra &&
              contentWidth >=
                  jux.BarDimensions(collectionBar).minimumExtentDp
                          .toNum()
                          .toDouble() +
                      jux.BarDimensions(activeBar).minimumExtentDp
                          .toNum()
                          .toDouble() +
                      jux.BarDimensions(relatedBar!).minimumExtentDp
                          .toNum()
                          .toDouble();
          final relatedIsActive =
              supported &&
              related != null &&
              hasRelatedBinding &&
              state.canReturnFromRelated;
          final showRelated = canShowThree || relatedIsActive;
          final showItem = !relatedIsActive || canShowThree;
          final showCollection = showItem
              ? itemAndCollectionFit
              : supported &&
                    widget.sizeClass >= WorkspaceSizeClass.medium &&
                    contentWidth >=
                        jux.BarDimensions(collectionBar!).minimumExtentDp
                                .toNum()
                                .toDouble() +
                            jux.BarDimensions(relatedBar!).minimumExtentDp
                                .toNum()
                                .toDouble();
          final split =
              (showCollection ? 1 : 0) +
                  (showItem ? 1 : 0) +
                  (showRelated ? 1 : 0) >
              1;

          Widget pane(
            jux.PanelDef shown, {
            required bool fromCollection,
            required bool split,
            bool fromRelated = false,
          }) {
            final commands = shown.commands
                .where(
                  (c) =>
                      _permitted(c.command) &&
                      (c.command != 'related' ||
                          (supported &&
                              !showRelated &&
                              related != null &&
                              state.canOpenRelated)) &&
                      (c.command != 'back' || _owner.canGoBack),
                )
                .toList();
            void run(String command) {
              if (state == _owner.active &&
                  state.currentVisit == visit &&
                  (fromCollection || state.activePanel == shown.key)) {
                _command(state, command, fromCollection: fromCollection);
              }
            }

            return LayoutBuilder(
              builder: (context, constraints) {
                final left = split
                    ? (PanelPlacement.maybeOf(context)?.left ?? 0.0)
                    : 0.0;
                List<Rect> local(List<Rect> sections) {
                  final paneRect = Rect.fromLTWH(
                    left,
                    0,
                    constraints.maxWidth,
                    geometry.panelContentHeight,
                  );
                  return [
                    for (final section in sections)
                      if (section
                          .shift(-geometry.surfaceBounds.topLeft)
                          .overlaps(paneRect))
                        section
                            .shift(-geometry.surfaceBounds.topLeft)
                            .intersect(paneRect)
                            .shift(Offset(-left, 0)),
                  ];
                }

                // For Collection panels with adaptive views, wrap toolbar+body in
                // StateRenderer to rebuild only when collectionView preference changes.
                // This prevents unnecessary rebuilds of Detail and Related panel headers.
                if (shown.uix == jux.UIX.collectionPanel &&
                    shown.collectionView != null &&
                    !fromRelated) {
                  return widget.registry.render(
                    RendererRole.panel,
                    shown.uix.i,
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PanelTopBar(
                          title: resolveName(context, shown.textReference()),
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
                        Expanded(
                          child: StateRenderer<jux.SurfaceController>(
                            router: _owner.router,
                            handle: state.handle,
                            interests: const {'collectionView'},
                            builder: (context, _) {
                              // Recalculate layout resolution when preference changes
                              final visibleWidth = constraints.maxWidth;
                              final effectiveBar =
                                  workspace?.panelBar(shown.bar) ?? shown.bar;
                              final barSpan = effectiveBar.span
                                  .toNum()
                                  .toDouble();
                              final inheritedCapacity = workspace?.capacity;
                              final preference =
                                  _owner.getCollectionViewPreference(
                                    shown.key,
                                  ) ??
                                  shown.collectionView!.defaultMode;
                              final resolver =
                                  const jux.CollectionLayoutResolver();
                              final layoutResolution = resolver.resolve(
                                visibleWidth: visibleWidth,
                                barSpan: barSpan,
                                allowedModes: shown.collectionView!.modes,
                                preference: preference,
                                inheritedCapacity: inheritedCapacity,
                              );

                              // Recreate body with new layout resolution
                              final body = _body(
                                state,
                                shown,
                                fromCollection: fromCollection,
                                fromRelated: false,
                                collectionAsTable:
                                    Theme.of(context).platform ==
                                        TargetPlatform.macOS &&
                                    slots?.collectionRole == 'major',
                                layoutResolution: layoutResolution,
                              );

                              return Column(
                                children: [
                                  StateRenderer<jux.SurfaceController>(
                                    router: _owner.router,
                                    handle: state.handle,
                                    visit: fromCollection ? null : visit,
                                    interests: const {'hasChanges', 'isSaving'},
                                    builder: (context, current) => PanelToolbar(
                                      panelKey: shown.key,
                                      height: geometry.toolbarHeight,
                                      sections: local(
                                        geometry.toolbarUsableSections,
                                      ),
                                      commands: commands,
                                      onCommand: run,
                                      showBack:
                                          !fromCollection &&
                                          _owner.canGoBack &&
                                          _permitted('back') &&
                                          !commands.any(
                                            (c) => c.command == 'back',
                                          ),
                                      onBack: () => run('back'),
                                      isEnabled: (command) => switch (command) {
                                        'save' =>
                                          !current.isSaving &&
                                              current.hasChanges &&
                                              current.draftRecord != null &&
                                              FormBody.canSave(
                                                shown,
                                                current.draftRecord!,
                                              ),
                                        'back' ||
                                        'cancel' ||
                                        'create' => !current.isSaving,
                                        _ => true,
                                      },
                                      collectionView: shown.collectionView,
                                      resolution: layoutResolution,
                                      currentPreference: preference,
                                      onViewPreferenceChanged: (pref) {
                                        _owner.setCollectionViewPreference(
                                          state,
                                          shown.key,
                                          pref,
                                        );
                                      },
                                    ),
                                  ),
                                  if (state.isLoading || state.isSaving)
                                    const LinearProgressIndicator(),
                                  if (!fromCollection &&
                                      (state.saveError ??
                                              state.refreshWarning) !=
                                          null)
                                    Text(
                                      (state.saveError ??
                                          state.refreshWarning)!,
                                    ),
                                  if (shown.uix == jux.UIX.collectionPanel &&
                                      state.loadError != null)
                                    ListTile(
                                      title: Text(state.loadError!),
                                      trailing: TextButton(
                                        onPressed: () => run('refresh'),
                                        child: Text(
                                          resolveSharedMessage(
                                            context,
                                            'field.retry',
                                          ),
                                        ),
                                      ),
                                    ),
                                  Expanded(
                                    child: KeyedSubtree(
                                      key: PageStorageKey((
                                        state.handle,
                                        shown.key,
                                        fromCollection ? null : visit,
                                      )),
                                      child: body,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    binding: placement(shown, fromRelated),
                  );
                }

                // Calculate collection layout resolution if needed
                jux.CollectionLayoutResolution? layoutResolution;
                if (shown.uix == jux.UIX.collectionPanel &&
                    shown.collectionView != null &&
                    !fromRelated) {
                  final visibleWidth = constraints.maxWidth;
                  final effectiveBar =
                      workspace?.panelBar(shown.bar) ?? shown.bar;
                  final barSpan = effectiveBar.span.toNum().toDouble();

                  // Get inherited capacity from workspace if available
                  final inheritedCapacity = workspace?.capacity;

                  // Get preference from WorkspaceController, fallback to defaultMode
                  final preference =
                      _owner.getCollectionViewPreference(shown.key) ??
                      shown.collectionView!.defaultMode;

                  final resolver = const jux.CollectionLayoutResolver();
                  layoutResolution = resolver.resolve(
                    visibleWidth: visibleWidth,
                    barSpan: barSpan,
                    allowedModes: shown.collectionView!.modes,
                    preference: preference,
                    inheritedCapacity: inheritedCapacity,
                  );
                }

                Widget body = _body(
                  state,
                  shown,
                  fromCollection: fromCollection,
                  fromRelated: fromRelated,
                  collectionAsTable:
                      Theme.of(context).platform == TargetPlatform.macOS &&
                      !fromRelated &&
                      slots?.collectionRole == 'major',
                  layoutResolution: layoutResolution,
                );
                if (layoutResolution == null) {
                  body = BarLayout.active(
                    bar: workspace?.panelBar(shown.bar) ?? shown.bar,
                    child: body,
                  );
                  if (definition.bar case final bar?) {
                    body = BarLayout.active(bar: bar, child: body);
                  }
                }
                return widget.registry.render(
                  RendererRole.panel,
                  shown.uix.i,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PanelTopBar(
                        title: resolveName(context, shown.textReference()),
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
                        visit: fromCollection ? null : visit,
                        interests: const {'hasChanges', 'isSaving'},
                        builder: (context, current) => PanelToolbar(
                          panelKey: shown.key,
                          height: geometry.toolbarHeight,
                          sections: local(geometry.toolbarUsableSections),
                          commands: commands,
                          onCommand: run,
                          showBack:
                              !fromCollection &&
                              (!fromRelated || state.canReturnFromRelated) &&
                              _owner.canGoBack &&
                              _permitted('back') &&
                              !commands.any((c) => c.command == 'back'),
                          onBack: () => fromRelated
                              ? _command(state, 'back')
                              : run('back'),
                          isEnabled: (command) => switch (command) {
                            'save' =>
                              !current.isSaving &&
                                  current.hasChanges &&
                                  current.draftRecord != null &&
                                  FormBody.canSave(shown, current.draftRecord!),
                            'back' || 'cancel' || 'create' => !current.isSaving,
                            _ => true,
                          },
                          // View selector for adaptive collection views
                          collectionView: !fromRelated
                              ? shown.collectionView
                              : null,
                          resolution: !fromRelated ? layoutResolution : null,
                          currentPreference:
                              !fromRelated && shown.collectionView != null
                              ? _owner.getCollectionViewPreference(shown.key)
                              : null,
                          onViewPreferenceChanged:
                              !fromRelated && shown.collectionView != null
                              ? (preference) {
                                  _owner.setCollectionViewPreference(
                                    state,
                                    shown.key,
                                    preference,
                                  );
                                }
                              : null,
                        ),
                      ),
                      if (fromRelated &&
                          (slots?.relatedMapModelId != null ||
                              slots?.relatedQueryId != null ||
                              slots?.relatedTableQueryId != null ||
                              slots?.relatedItemsQueryId != null))
                        Wrap(
                          children: [
                            for (final group in [
                              if (slots?.relatedMapQueryId != null) 'mapx',
                              if (slots?.relatedQueryId != null) 'fields',
                              if (slots?.relatedTableQueryId != null) 'tables',
                              if (slots?.relatedItemsKind == 'column_fields')
                                'fields',
                              if (slots?.relatedItemsKind == 'table_columns' ||
                                  slots?.relatedItemsKind == 'field_columns')
                                'columns',
                            ])
                              Semantics(
                                selected: state.relatedGroup == group,
                                child: TextButton(
                                  style: TextButton.styleFrom(
                                    backgroundColor: state.relatedGroup == group
                                        ? Theme.of(context)
                                              .colorScheme
                                              .secondaryContainer
                                        : null,
                                  ),
                                  onPressed: () {
                                    if (state == _owner.active &&
                                        state.currentVisit == visit) {
                                      state.openRelated(group: group);
                                    }
                                  },
                                  child: Text(
                                    resolveSharedMessage(
                                      context,
                                      'related.$group',
                                      fallback: switch (group) {
                                        'mapx' => 'MapX',
                                        'tables' => 'Tables',
                                        'columns' => 'Columns',
                                        _ => 'Fields',
                                      },
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      if ((!fromRelated &&
                              (state.isLoading || state.isSaving)) ||
                          (fromRelated && state.relatedLoading))
                        const LinearProgressIndicator(),
                      if (!fromCollection &&
                          !fromRelated &&
                          (state.saveError ?? state.refreshWarning) != null)
                        Text((state.saveError ?? state.refreshWarning)!),
                      if (fromRelated && state.activeRelatedError != null)
                        ListTile(
                          title: Text(state.activeRelatedError!),
                          trailing: TextButton(
                            onPressed: state.loadRelated,
                            child: Text(
                              resolveSharedMessage(context, 'field.retry'),
                            ),
                          ),
                        ),
                      if (!fromRelated &&
                          shown.uix == jux.UIX.collectionPanel &&
                          state.loadError != null)
                        ListTile(
                          title: Text(state.loadError!),
                          trailing: TextButton(
                            onPressed: () => run('refresh'),
                            child: Text(
                              resolveSharedMessage(context, 'field.retry'),
                            ),
                          ),
                        ),
                      Expanded(
                        child: KeyedSubtree(
                          key: PageStorageKey((
                            state.handle,
                            shown.key,
                            fromCollection || fromRelated ? null : visit,
                          )),
                          child: body,
                        ),
                      ),
                    ],
                  ),
                  binding: placement(shown, fromRelated),
                );
              },
            );
          }

          final activePane = pane(panel, fromCollection: false, split: split);
          final content = supported
              ? BarLayout(
                  resizable: true,
                  surfaceKey: definition.key,
                  children: [
                    if (collectionFirst)
                      BarItem(
                        layoutKey: 'collection',
                        textRef: collection.textReference(),
                        bar: collection.bar,
                        visible: showCollection,
                        child: pane(
                          collection,
                          fromCollection: true,
                          split: split,
                        ),
                      ),
                    BarItem(
                      layoutKey: 'item',
                      textRef: panel.textReference(),
                      bar: panel.bar,
                      visible: showItem,
                      child: activePane,
                    ),
                    if (!collectionFirst)
                      BarItem(
                        layoutKey: 'collection',
                        textRef: collection.textReference(),
                        bar: collection.bar,
                        visible: showCollection,
                        child: pane(
                          collection,
                          fromCollection: true,
                          split: split,
                        ),
                      ),
                    if (related != null && hasRelatedBinding)
                      BarItem(
                        layoutKey: 'related',
                        textRef: related.textReference(),
                        bar: related.bar,
                        visible: showRelated,
                        child: pane(
                          related,
                          fromCollection: false,
                          fromRelated: true,
                          split: split,
                        ),
                      ),
                  ],
                )
              : activePane;
          return PopScope(
            canPop: !_owner.canGoBack,
            onPopInvokedWithResult: (popped, _) {
              if (!popped &&
                  Scaffold.maybeOf(context)?.isDrawerOpen != true &&
                  Scaffold.maybeOf(context)?.isEndDrawerOpen != true) {
                _command(state, 'back');
              }
            },
            child: Padding(
              padding: geometry.panelInsets,
              child: SingleChildScrollView(
                primary: false,
                child: SizedBox(
                  height: geometry.panelContentHeight,
                  child: content,
                ),
              ),
            ),
          );
        },
      ),
      binding: surfaceBinding,
    );
  }

  Widget _body(
    jux.SurfaceController state,
    jux.PanelDef panel, {
    bool fromCollection = false,
    bool fromRelated = false,
    bool collectionAsTable = false,
    jux.CollectionLayoutResolution? layoutResolution,
  }) {
    final registry = widget.registry;
    if (panel.uix == jux.UIX.collectionPanel) {
      final rows = fromRelated
          ? switch (state.relatedGroup) {
              'mapx' => state.relatedMaps,
              'tables' => state.relatedTables,
              _ => state.relatedRecords,
            }
          : state.records;
      if (rows.isEmpty &&
          !(fromRelated ? state.relatedLoading : state.isLoading) &&
          (fromRelated ? state.activeRelatedError : state.loadError) == null) {
        return Center(
          child: Text(
            resolveSharedMessage(
              context,
              'collection.empty',
              fallback: 'No records',
            ),
          ),
        );
      }

      // Use new adaptive CollectionViewBody if collectionView is defined
      // Related panels use legacy rendering (always List mode)
      if (panel.collectionView != null &&
          !fromRelated &&
          layoutResolution != null) {
        return CollectionViewBody(
          panel: panel,
          rows: rows,
          selectedId: state.selectedRecord?['i'],
          onSelectRow: (id) {
            _command(
              state,
              'select_row',
              id: id,
              fromCollection: fromCollection,
            );
          },
          registry: registry,
          resolution: layoutResolution,
        );
      }

      // Use the same row owner in legacy and adaptive layouts.
      return LayoutBuilder(
        builder: (context, box) => CollectionViewBody(
          key: fromRelated
              ? PageStorageKey((state.selectedRecord?['i'], state.relatedGroup))
              : null,
          panel: panel,
          rows: rows,
          registry: registry,
          legacy: true,
          resolution: jux.CollectionLayoutResolution(
            mode: collectionAsTable && panel.fields.isNotEmpty
                ? jux.CollectionViewMode.table
                : jux.CollectionViewMode.list,
            minimumBodyWidth: box.maxWidth,
          ),
          selectedId: fromRelated
              ? switch (state.relatedGroup) {
                  'mapx' => state.selectedRelatedMapId,
                  'tables' => state.selectedRelatedTableId,
                  _ => state.selectedRelatedId,
                }
              : state.selectedRecord?['i'],
          onSelectRow: (id) {
            if (fromRelated) {
              state.selectRelatedRecord(id, group: state.relatedGroup);
            } else {
              _command(
                state,
                'select_row',
                id: id,
                fromCollection: fromCollection,
              );
            }
          },
        ),
      );
    }
    if (panel.uix == jux.UIX.inspectionPanel) {
      final row = state.selectedRecord;
      if (row == null) {
        return Center(
          child: Text(
            resolveSharedMessage(
              context,
              'collection.unselected',
              fallback: 'No record selected',
            ),
          ),
        );
      }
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
                    title: Text(
                      resolveName(
                        context,
                        field.textReference(
                          panelKey: panel.key,
                          schemaRef: panel.dataSchemaRef,
                        ),
                      ),
                    ),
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
              panelKey: panel.key,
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
        isSaving: state.isSaving,
        client: widget.client,
        bindField: (code, build) => StateRenderer<jux.SurfaceController>(
          router: _owner.router,
          handle: state.handle,
          visit: visit,
          interests: {
            'field.$code',
            for (final field in panel.fields)
              if (field.key == code)
                for (final source
                    in field.dimensionPins?.values ?? const <String>[])
                  'field.$source',
          },
          builder: (context, current) => current.currentVisit == visit
              ? build(current.draftRecord!)
              : const SizedBox.shrink(),
        ),
        channelId: widget.host.session.channelId,
        onChanged: (code, value) =>
            _owner.updateField(state, visit, code, value),
        dimensionSets: widget.host.dimensionSets,
        pendingChoices: (field) => state.typeChoices(visit, field),
        canApply: (field, original, pins) {
          final record = state.draftRecord;
          return mounted &&
              state == _owner.active &&
              state.currentVisit == visit &&
              !state.isSaving &&
              _permitted('save') &&
              record != null &&
              record[field.key] == original &&
              pins.entries.every((pin) => record[pin.key] == pin.value);
        },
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
