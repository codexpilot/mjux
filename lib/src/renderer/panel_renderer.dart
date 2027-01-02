import 'package:flutter/widgets.dart';
import 'package:jcore/jux.dart';

import 'renderer.dart';

/// The two trailing values shown on the TableX collection cards.
final class CollectionRowSummary {
  const CollectionRowSummary({
    required this.topTrailing,
    required this.topSemantics,
    required this.bottomTrailing,
    required this.bottomSemantics,
  });

  final String topTrailing, topSemantics;
  final String bottomTrailing, bottomSemantics;
}

abstract interface class AbstractRenderer<TState> {
  Widget render(
    BuildContext context,
    TState view,
    void Function(RendererEvent event) emit,
  );
}

sealed class RendererEvent {
  const RendererEvent();
  String get name;
  Map<String, Object?> get properties => const {};
}

final class RowSelected extends RendererEvent {
  const RowSelected(this.id);
  final Object id;
  @override
  String get name => 'select';
  @override
  Map<String, Object?> get properties => {'id': id};
}

final class FieldChanged extends RendererEvent {
  const FieldChanged(this.field, this.value);
  final String field;
  final Object? value;
  @override
  String get name => 'change';
  @override
  Map<String, Object?> get properties => {'field': field, 'value': value};
}

final class ActionXInvoked extends RendererEvent {
  const ActionXInvoked(this.name);
  @override
  final String name;
}

/// Built-in presentation and edit requests use the same owner and visit
/// checks as Workspace actions. The Surface controls their effects.
sealed class PanelRequest extends RendererEvent {
  const PanelRequest();
}

final class ChangeMode extends PanelRequest {
  const ChangeMode();
  @override
  String get name => 'changeMode';
}

/// A null preference restores the view assigned by the current layout.
final class ChangeCollectionView extends PanelRequest {
  const ChangeCollectionView(this.preference);
  final int? preference;
  @override
  String get name => 'changeCollectionView';
}

final class ChangeCollection extends PanelRequest {
  const ChangeCollection(this.query);
  final CollectionQuery query;
  @override
  String get name => 'changeCollection';
}

final class ResolveConflict extends PanelRequest {
  const ResolveConflict(this.field, {required this.useRemote});
  final String field;
  final bool useRemote;
  @override
  String get name => 'resolveConflict';
}

final class RetryRead extends PanelRequest {
  const RetryRead();
  @override
  String get name => 'retryRead';
}

/// The renderer receives scalar fields and read-only snapshots, never an
/// editable RecordX, a StateRouter handle or a controller reference.
final class PanelView {
  PanelView({
    required PanelPlacementDef placement,
    String? keyOverride,
    String? labelOverride,
    required this.mode,
    required this.visit,
    this.draftRevision,
    required this.selectedId,
    this.parentId,
    required this.saving,
    required this.loading,
    required this.panelIssue,
    required Map<String, PanelIssue> fieldIssues,
    this.revealField,
    required this.canRetry,
    required bool Function(String) enabled,
    required Map<String, FieldConflict> conflicts,
    required this.recovery,
    required List<Map<String, dynamic>> rows,
    this.collectionPage,
    int? viewPreference,
    this.showFirstLastPageButtons = true,
    Map<Object, CollectionRowSummary> rowSummaries = const {},
    required Map<String, dynamic>? record,
    required Map<String, Map<Object, String>> choices,
    required bool Function(String) permitted,
  }) : key = keyOverride ?? placement.key,
       conflicts = Map.unmodifiable(conflicts),
       label = labelOverride ?? placement.label,
       definition = placement.content.definition,
       actionBarConfig = placement.actionBar,
       fieldIssues = Map.unmodifiable(fieldIssues),
       alert = placement.content.showAlert
           ? panelIssue ?? fieldIssues.values.firstOrNull
           : null,
       closeAction = placement.content.closeAction,
       actions = List.unmodifiable(
         placement.content.actions.where(
           (c) => placement.events.containsKey(c.key) && permitted(c.key),
         ),
       ),
       _enabled = Set.unmodifiable(placement.events.keys.where(enabled)),
       rows = List.unmodifiable(
         rows.map((r) => Map<String, dynamic>.unmodifiable(r)),
       ),
       rowSummaries = Map.unmodifiable(rowSummaries),
       record = record == null ? null : Map.unmodifiable(record),
       choices = Map.unmodifiable({
         for (final e in choices.entries)
           e.key: Map<Object, String>.unmodifiable(e.value),
       }) {
    final content = placement.content;
    final collection = definition.uix == UIX.collectionPanel;
    final direct = {
      for (final a in actions)
        if (a.priority != ActionXPriority.pinned && a.key != closeAction)
          a.key: a,
    };
    final menus = <PanelActionMenu, List<ActionX>>{};
    for (final menu in content.actionMenus) {
      final items = menu.items.map(direct.remove).whereType<ActionX>().toList();
      if (items.isNotEmpty) menus[menu] = List.unmodifiable(items);
    }
    actionMenus = Map.unmodifiable(menus);
    actionBar = List.unmodifiable(direct.values);
    final manual = placement.allowModeChange && permitted('changeMode');
    canChangeMode = !collection && manual && content.special != null;
    availableViews = collection && manual
        ? placement.collectionViews
        : const {};
    this.viewPreference = canSelectView(viewPreference) ? viewPreference : null;

    // Prefer the layout's fields. Use the other authorized body only when
    // it supplies a view (e.g. Table) absent from the assigned one.
    final assigned = content.body(mode);
    body =
        this.viewPreference == null ||
            assigned.panel.collectionView!.modes.contains(this.viewPreference)
        ? assigned
        : mode == PanelMode.special
        ? content.standard
        : content.special!;
  }

  final String key, label;
  final PanelDef definition;
  final PanelActionBarConfig actionBarConfig;
  final PanelMode mode;
  late final PanelBody body;
  late final bool canChangeMode;
  late final Set<int> availableViews;
  late final int? viewPreference;
  bool get canChangeView => availableViews.length > 1;
  bool canSelectView(int? preference) =>
      canChangeView &&
      (preference == null || availableViews.contains(preference));
  final List<ActionX> actions;
  final String? closeAction, revealField;
  final PanelIssue? panelIssue, alert;
  final Map<String, PanelIssue> fieldIssues;
  final Set<String> _enabled;
  ActionX? get back =>
      actions.where((a) => a.priority == ActionXPriority.pinned).firstOrNull;
  ActionX? get close => actions.where((c) => c.key == closeAction).firstOrNull;
  late final Map<PanelActionMenu, List<ActionX>> actionMenus;
  late final List<ActionX> actionBar;

  bool canInvoke(String name) =>
      _enabled.contains(name) && actions.any((c) => c.key == name);
  final List<Map<String, dynamic>> rows;
  final CollectionPage? collectionPage;
  final bool showFirstLastPageButtons;
  final Map<Object, CollectionRowSummary> rowSummaries;
  final Map<String, dynamic>? record;
  final Map<String, Map<Object, String>> choices;
  final Object? selectedId, parentId;
  final VisitToken? visit;
  final int? draftRevision;
  final bool saving, loading, canRetry;
  final Map<String, FieldConflict> conflicts;
  final String? recovery;
}

abstract interface class IPanel implements AbstractRenderer<PanelView> {}

abstract class AbstractPanelBody implements AbstractRenderer<PanelView> {
  const AbstractPanelBody();
}

/// Keeps enrollment stable across a resize. A callback from an old renderer
/// must also fail between a visit change and the next Flutter build.
class BoundPanel<T> extends StatefulWidget {
  const BoundPanel({
    super.key,
    required this.router,
    required this.handle,
    required this.placement,
    required this.renderer,
    required this.project,
    required this.visit,
    required this.dispatch,
    required this.request,
    this.interests,
  });
  final StateRouter router;
  final StateHandle handle;
  final PanelPlacementDef placement;
  final IPanel renderer;
  final PanelView Function(T) project;
  final Object? Function(T) visit;
  final void Function(T, PanelAction) dispatch;
  final void Function(T, PanelView, PanelRequest) request;
  final Set<String>? interests;
  @override
  State<BoundPanel<T>> createState() => _BoundPanelState<T>();
}

class _BoundPanelState<T> extends State<BoundPanel<T>> {
  int _generation = 0;

  @override
  void didUpdateWidget(BoundPanel<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.router != oldWidget.router ||
        widget.handle != oldWidget.handle ||
        widget.placement != oldWidget.placement ||
        widget.renderer != oldWidget.renderer) {
      _generation++;
    }
  }

  @override
  Widget build(BuildContext context) => StateRenderer<T>(
    router: widget.router,
    handle: widget.handle,
    interests: widget.interests,
    builder: (context, owner) {
      final binding = widget;
      final generation = _generation;
      final visit = binding.visit(owner);
      final view = binding.project(owner);
      return binding.renderer.render(context, view, (event) {
        if (!mounted || generation != _generation) return;
        if (event is PanelRequest) {
          final allowed = switch (event) {
            ChangeMode() => view.canChangeMode,
            ChangeCollectionView(:final preference) => view.canSelectView(
              preference,
            ),
            ChangeCollection() => view.collectionPage != null,
            ResolveConflict(:final field) =>
              view.visit != null && view.conflicts.containsKey(field),
            RetryRead() => view.canRetry,
          };
          if (allowed) {
            binding.router.dispatch<T>(binding.handle, (live) {
              if (identical(owner, live) && visit == binding.visit(live)) {
                // A menu can remain open after the available views change.
                if (event is ChangeCollectionView &&
                    !widget.project(live).canSelectView(event.preference)) {
                  return;
                }
                binding.request(live, view, event);
              }
            });
          }
          return;
        }
        final mapping = binding.placement.events[event.name];
        if (mapping == null) return;
        if (event is ActionXInvoked && !view.canInvoke(event.name)) {
          return;
        }
        if (event is FieldChanged &&
            !view.body.panel.fields.any(
              (f) => f.key == event.field && !f.readOnly,
            )) {
          return;
        }
        binding.router.dispatch<T>(binding.handle, (live) {
          if (!identical(owner, live) || visit != binding.visit(live)) return;
          if (event is ActionXInvoked) {
            final current = widget.project(live);
            if (view.draftRevision != current.draftRevision ||
                !current.canInvoke(event.name)) {
              return;
            }
          }
          final action = mapping.tryResolve(event.properties);
          if (action != null) widget.dispatch(live, action);
        });
      });
    },
  );
}
