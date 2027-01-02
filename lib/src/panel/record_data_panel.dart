import 'package:jcore/jux.dart';
import 'package:material_ui/material_ui.dart';

import '../control/data_type_field.dart';
import '../control/dimensional_selector.dart';
import '../layout/bar_layout.dart';
import '../layout/stacked_panels.dart';
import '../localization/message_resolver.dart';
import '../renderer/panel_renderer.dart';
import '../renderer/renderer_registry.dart';
import 'collection_controls.dart';
import 'collection_view_body.dart';
import 'collection_viewport.dart';
import 'action_bar.dart';
import 'panel_frame.dart';

export 'panel_frame.dart';

const _registry = RendererRegistry.defaults();

String panelIssueText(BuildContext context, PanelIssue issue) =>
    resolveName(context, issue.message, args: issue.arguments);

/// One shell across modes. The host chooses the title menu's scope.
class RecordDataPanel implements IPanel {
  const RecordDataPanel(
    this.bars,
    this.options,
    this.activate, {
    this.pendingChoices,
    this.actionOptions,
    this.paginationRightInset = 0,
    this.corners = EdgeInsets.zero,
    this.toolbarEndInset = 0,
    this.formBottomInset = 0,
  }) : collectionTabs = null,
       inspectionFooter = null;

  /// The workspace supplies routing. Collections choose views in the action bar.
  const RecordDataPanel.workspace(
    this.bars, {
    this.collectionTabs,
    this.inspectionFooter,
    this.pendingChoices,
    this.actionOptions,
    this.paginationRightInset = 0,
    this.corners = EdgeInsets.zero,
    this.toolbarEndInset = 0,
    this.formBottomInset = 0,
  }) : options = const [],
       activate = null;

  /// A host can switch between collections in the full-width title row.
  final Widget? collectionTabs;

  /// Related content scrolls with the projected read-only fields.
  final Widget? inspectionFooter;

  final PanelActionBarConfig? actionOptions;
  final double formBottomInset;
  final EdgeInsets corners;
  final double toolbarEndInset;
  final double paginationRightInset;
  final PanelBarSizes bars;
  final List<PanelPlacementDef> options;
  final ValueChanged<String>? activate;
  final Map<String, String> Function(VisitToken, String)? pendingChoices;

  @override
  Widget render(
    BuildContext context,
    PanelView view,
    ValueChanged<RendererEvent> emit,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final def = view.definition;
    final back = view.back;
    final AbstractPanelBody body = switch (def.uix) {
      UIX.collectionPanel => const _CollectionBody(),
      UIX.inspectionPanel => _InspectionBody(inspectionFooter),
      UIX.formPanel => _FormBody(pendingChoices, formBottomInset),
      _ => throw StateError('Unknown Panel ${def.key}'),
    };
    final compact =
        def.uix == UIX.collectionPanel &&
        view.collectionPage != null &&
        StackedPanelScope.contains(context);
    final query = view.collectionPage?.query;
    final count = !compact
        ? null
        : MaterialLocalizations.of(context)
              .formatDecimal(view.collectionPage!.total);
    final titleStyle = theme.textTheme.titleMedium!.copyWith(
      fontSize: bars.font,
      fontWeight: FontWeight.w600,
    );
    final countStyle = theme.textTheme.bodyMedium!.copyWith(
      color: colors.onSurfaceVariant,
    );
    final menu =
        (activate != null && (options.length > 1 || view.close != null)) ||
        view.canChangeMode;
    final title = Text(
      view.label,
      key: ValueKey('${view.key}-title'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: titleStyle,
    );
    final label = PanelFrame.measure(context, view.label, titleStyle);
    final suffix = count == null
        ? 0.0
        : PanelFrame.measure(context, ' · ', countStyle).width +
              PanelFrame.measure(context, count, countStyle).width;
    final tabs = def.uix == UIX.collectionPanel ? collectionTabs : null;
    final heading = Row(
      key: ValueKey('${view.key}-heading'),
      children: [
        Expanded(
          child:
              tabs ??
              _titleMenu(
                context,
                view,
                emit,
                title,
                count: count,
                countStyle: countStyle,
              ),
        ),
        if (view.alert case final reason?)
          Tooltip(
            key: ValueKey('${view.key}-alert'),
            message: panelIssueText(context, reason),
            child: Icon(Icons.error_outline, color: colors.error, size: 20),
          ),
      ],
    );
    final bar = ActionBar(view: view, emit: emit);
    return _registry.render(
      RendererRole.panel,
      def.uix.i,
      Material(
        color: colors.surface,
        child: PanelFrame(
          bars: bars,
          titleColor: colors.surfaceContainerLow,
          toolbarEndInset: toolbarEndInset,
          title: heading,
          titleSize: tabs != null
              ? null
              : Size(
                  label.width +
                      suffix +
                      (menu ? 24 : 0) +
                      (view.alert != null ? 20 : 0),
                  label.height,
                ),
          titlePadding: EdgeInsetsDirectional.only(
            start: back == null ? 14 : 4,
            end: 14,
          ),
          corners: corners,
          leading: back == null
              ? null
              : IconButton(
                  key: ValueKey('${view.key}-${back.key}'),
                  tooltip: resolveName(
                    context,
                    back.textReference(panelKey: def.key),
                  ),
                  icon: const Icon(Icons.arrow_back),
                  onPressed: view.canInvoke(back.key)
                      ? () => emit(ActionXInvoked(back.key))
                      : null,
                ),
          config: actionOptions ?? view.actionBarConfig,
          scrollIdentity: (
            view.key,
            view.parentId,
            view.visit,
            query?.filter,
            query?.sortBy,
            query?.descending,
            query?.page,
            view.viewPreference,
            def.uix == UIX.collectionPanel ? null : view.selectedId,
          ),
          actionCount: bar.count + (compact ? 2 : 0),
          toolbar: compact
              ? StackedCollectionActions(
                  key: ValueKey((view.key, view.parentId)),
                  view: view,
                  emit: emit,
                )
              : bar,
          body: CollectionControls(
            view: view,
            emit: emit,
            compact: compact,
            rightInset: paginationRightInset,
            child: LayoutBuilder(
              builder: (context, box) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (view.saving || view.loading)
                    const Center(
                      child: SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else if (def.uix == UIX.collectionPanel &&
                      view.collectionPage == null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        view.rows.length == 1
                            ? '1 row'
                            : '${view.rows.length} rows',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  if (view.panelIssue case final error?)
                    Container(
                      constraints: BoxConstraints(
                        maxHeight: box.maxHeight * .45,
                      ),
                      color: colors.errorContainer,
                      child: Row(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              primary: false,
                              padding: const EdgeInsets.all(8),
                              child: Text(
                                panelIssueText(context, error),
                                style: TextStyle(
                                  color: colors.onErrorContainer,
                                ),
                              ),
                            ),
                          ),
                          if (view.canRetry)
                            IconButton(
                              key: ValueKey('${view.key}-retry'),
                              tooltip: resolveName(
                                context,
                                UxTextReference.single(
                                  'command.retry',
                                  'Retry',
                                ),
                              ),
                              onPressed: () => emit(const RetryRead()),
                              icon: const Icon(Icons.replay),
                            ),
                        ],
                      ),
                    ),
                  Expanded(child: body.render(context, view, emit)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _titleMenu(
    BuildContext context,
    PanelView view,
    ValueChanged<RendererEvent> emit,
    Widget title, {
    required String? count,
    required TextStyle countStyle,
  }) {
    final switchPlacement = activate;
    final canSwitch = switchPlacement != null && options.length > 1;
    final close = switchPlacement == null ? null : view.close;
    final hasActions = view.canChangeMode || close != null;
    final hasMenu = canSwitch || hasActions;
    if (!hasMenu && count == null) return title;
    final label = LayoutBuilder(
      builder: (context, box) {
        final menuWidth = hasMenu ? 24.0 : 0.0;
        return Row(
          children: [
            Flexible(child: title),
            if (hasMenu) const Icon(Icons.expand_more, size: 24),
            if (count != null)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: (box.maxWidth - menuWidth).clamp(0, box.maxWidth),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(' · ', style: countStyle),
                    Flexible(
                      child: Text(
                        count,
                        key: ValueKey('${view.key}-count'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: countStyle,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
    if (!hasMenu) return label;

    return MenuAnchor(
      key: ValueKey((
        view.key,
        view.visit,
        options.map((p) => p.key).join(','),
      )),
      menuChildren: [
        if (canSwitch)
          for (final option in options)
            MenuItemButton(
              autofocus: option.key == view.key,
              leadingIcon: option.key == view.key
                  ? const Icon(Icons.check)
                  : const SizedBox.square(dimension: 24),
              onPressed: () => switchPlacement(option.key),
              child: Text(option.label),
            ),
        if (canSwitch && hasActions) const Divider(),
        if (view.canChangeMode)
          MenuItemButton(
            key: ValueKey('${view.key}-mode'),
            autofocus: !canSwitch,
            leadingIcon: const Icon(Icons.view_quilt_outlined),
            onPressed: () => emit(const ChangeMode()),
            child: Text(
              resolveName(
                context,
                UxTextReference.single('panel.changeMode', 'Change mode'),
              ),
            ),
          ),
        if (close != null)
          MenuItemButton(
            key: ValueKey('${view.key}-${close.key}'),
            autofocus: !canSwitch && !view.canChangeMode,
            leadingIcon: const Icon(Icons.close),
            onPressed: view.canInvoke(close.key)
                ? () => emit(ActionXInvoked(close.key))
                : null,
            child: Text(
              resolveName(
                context,
                UxTextReference.single('info.close', 'Close'),
              ),
            ),
          ),
      ],
      builder: (context, menu, child) => Semantics(
        button: true,
        expanded: menu.isOpen,
        child: InkWell(
          key: ValueKey('switch-${view.key}'),
          onTap: menu.isOpen ? menu.close : menu.open,
          onLongPress: menu.open,
          onSecondaryTap: menu.open,
          child: SizedBox.expand(child: label),
        ),
      ),
    );
  }
}

class _CollectionBody extends AbstractPanelBody {
  const _CollectionBody();
  @override
  Widget render(
    BuildContext context,
    PanelView view,
    ValueChanged<RendererEvent> emit,
  ) {
    final panel = view.body.panel;
    final config = panel.collectionView!;
    final query = view.collectionPage?.query;
    if (view.rows.isEmpty) {
      final filtered = query != null && query.filter.trim().isNotEmpty;
      return Center(
        child: Text(
          view.loading
              ? 'Loading…'
              : filtered
              ? resolveSharedMessage(
                  context,
                  'collection.noMatches',
                  fallback: 'No matches',
                )
              : 'No rows',
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final resolution = const CollectionLayoutResolver().resolve(
          visibleWidth: box.maxWidth,
          barSpan: WorkspaceBars.maybeOf(context)!.bar.span.toNum().toDouble(),
          allowedModes: config.modes,
          // The owner already applied the initial default. Choosing Auto
          // explicitly must also work when that default was a fixed mode.
          preference: view.canChangeView
              ? view.viewPreference ?? 'auto'
              : config.defaultMode,
        );
        final identity = (
          view.key,
          view.parentId,
          query?.filter,
          query?.sortBy,
          query?.descending,
          query?.page,
        );
        // A table's horizontal column offset must never scroll the cards.
        // Scope carousel restoration to this placement and result page.
        return CollectionViewport(
          key: resolution.isCarousel
              ? PageStorageKey(('carousel', identity))
              : query == null
              ? PageStorageKey((view.key, view.parentId))
              : ValueKey(identity),
          child: DataTableTheme(
            data: DataTableTheme.of(context)
                .copyWith(horizontalMargin: 12, columnSpacing: 20),
            child: CollectionViewBody(
              panel: panel,
              registry: _registry,
              rows: view.rows,
              rowSummaries: view.rowSummaries,
              selectedId: view.selectedId,
              onSelectRow: (id) => emit(RowSelected(id)),
              verticalScroll: view.body.verticalScroll,
              resolution: resolution,
            ),
          ),
        );
      },
    );
  }
}

Widget _fields(
  PanelView view,
  List<Widget> children, {
  double bottomInset = 0,
}) {
  final columns = view.body.columns ?? 1;
  final content = Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i += columns)
          Padding(
            padding: EdgeInsets.only(
              bottom: view.body.labels == 'inline' ? 8 : 16,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var j = 0; j < columns; j++)
                  Expanded(
                    child: i + j < children.length
                        ? children[i + j]
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
      ],
    ),
  );
  return view.body.verticalScroll
      ? SingleChildScrollView(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: content,
        )
      : ClipRect(
          child: OverflowBox(
            alignment: Alignment.topCenter,
            maxHeight: double.infinity,
            child: content,
          ),
        );
}

Widget _display(
  BuildContext context,
  FieldBinding field,
  Object? value, {
  bool inline = false,
}) {
  final theme = Theme.of(context);
  final label = Text(
    field.label,
    style: theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    ),
  );
  final text = Text(
    value?.toString() ?? '—',
    style: switch (field.key) {
      'n' => theme.textTheme.titleMedium,
      'c' => theme.textTheme.bodyMedium?.copyWith(fontFamily: 'monospace'),
      _ => theme.textTheme.bodyLarge,
    },
  );
  return _registry.render(
    RendererRole.control,
    field.control,
    inline
        ? Row(
            children: [
              Expanded(child: label),
              Expanded(flex: 2, child: text),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [label, const SizedBox(height: 4), text],
          ),
  );
}

class _InspectionBody extends AbstractPanelBody {
  const _InspectionBody(this.footer);
  final Widget? footer;
  @override
  Widget render(
    BuildContext context,
    PanelView view,
    ValueChanged<RendererEvent> emit,
  ) {
    if (view.record == null) {
      return const Center(child: Text('Select a record to inspect'));
    }
    return SelectionArea(
      child: _fields(view, [
        for (final field in view.body.panel.fields)
          _display(
            context,
            field,
            view.choices[field.key]?[view.record![field.key]] ??
                view.record![field.key],
            inline: view.body.labels == 'inline',
          ),
        ?footer,
      ]),
    );
  }
}

class _FormBody extends AbstractPanelBody {
  const _FormBody(this.pendingChoices, this.bottomInset);
  final Map<String, String> Function(VisitToken, String)? pendingChoices;
  final double bottomInset;
  @override
  Widget render(
    BuildContext context,
    PanelView view,
    ValueChanged<RendererEvent> emit,
  ) {
    if (view.recovery case final String text) {
      return _fields(view, [
        const Text('Copy unsaved changes before leaving this form'),
        SelectableText(text),
      ]);
    }
    if (view.record == null) {
      return const Center(child: Text('Edit a record or create a new one'));
    }
    return _fields(view, [
      for (final field in view.body.panel.fields) ...[
        _control(context, view, field, emit),
        if (view.conflicts[field.key] case final conflict?)
          _conflict(context, view, field, conflict, emit),
      ],
    ], bottomInset: bottomInset);
  }

  Widget _conflict(
    BuildContext context,
    PanelView view,
    FieldBinding field,
    FieldConflict conflict,
    ValueChanged<RendererEvent> emit,
  ) {
    String display(Object? value) =>
        view.choices[field.key]?[value] ?? value?.toString() ?? '—';
    return Material(
      color: Theme.of(context).colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${field.label} also changed remotely',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Text('Original · ${display(conflict.original)}'),
            Text('Refreshed · ${display(conflict.remote)}'),
            Wrap(
              children: [
                for (final remote in [false, true])
                  TextButton(
                    key: ValueKey('${field.key}-${remote ? 'remote' : 'mine'}'),
                    onPressed: () =>
                        emit(ResolveConflict(field.key, useRemote: remote)),
                    child: Text(remote ? 'Use refreshed' : 'Keep mine'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _control(
    BuildContext context,
    PanelView view,
    FieldBinding field,
    ValueChanged<RendererEvent> emit,
  ) {
    final value = view.record?[field.key];
    if (field.readOnly ||
        view.visit == null ||
        (view.selectedId != null &&
            const {'parent_table', 'parent_model'}.contains(field.control))) {
      return _display(context, field, view.choices[field.key]?[value] ?? value);
    }
    final key = ValueKey((view.visit, field.key));
    final issue = view.fieldIssues[field.key];
    final decoration = InputDecoration(
      labelText: field.label,
      errorText: issue == null ? null : panelIssueText(context, issue),
      errorMaxLines: 3,
      border: const OutlineInputBorder(),
    );
    final choices = view.choices[field.key];
    return _registry.render(
      RendererRole.control,
      field.control,
      _EditorFocus(
        key: key,
        reveal: view.revealField == field.key,
        builder: (focus) => switch (field.control) {
          'text' || 'int64' => _EditText(
            focusNode: focus,
            text: value?.toString() ?? '',
            numeric: field.control == 'int64',
            decoration: decoration,
            onChanged: (text) => emit(FieldChanged(field.key, text)),
          ),
          'dimensional_typex_selector' => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DimensionalTypeXSelector.bound(
                dimensionSet: field.resolvedDimensionSet!,
                dimensionStyle: field.dimensionStyle,
                choices: {
                  for (final e in choices!.entries)
                    (e.key as BigInt).toInt(): e.value,
                },
                pendingChoices: pendingChoices?.call(view.visit!, field.key),
                label: field.label,
                value: (value as BigInt?)?.toInt(),
                enabled: !view.saving,
                onChanged: (id) {
                  if (id != null) {
                    emit(FieldChanged(field.key, BigInt.from(id)));
                  }
                },
              ),
              if (issue != null)
                Text(
                  panelIssueText(context, issue),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
          'datatypex' => DataTypeField(
            choices: choices!,
            value: value,
            focusNode: focus,
            decoration: decoration,
            onChanged: view.saving
                ? null
                : (id) => emit(FieldChanged(field.key, id)),
          ),
          'typex_selector' ||
          'parent_table' ||
          'parent_model' => DropdownButtonFormField<Object>(
            focusNode: focus,
            key: ValueKey((
              key,
              value,
              choices!.containsKey(value),
              issue?.code,
            )),
            initialValue: choices.containsKey(value) ? value : null,
            decoration: decoration,
            isExpanded: true,
            items: [
              for (final e in choices.entries)
                DropdownMenuItem(
                  value: e.key,
                  child: Text(
                    e.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (id) => emit(FieldChanged(field.key, id)),
          ),
          _ => throw StateError('Unregistered editor'),
        },
      ),
    );
  }
}

class _EditorFocus extends StatefulWidget {
  const _EditorFocus({super.key, required this.reveal, required this.builder});
  final bool reveal;
  final Widget Function(FocusNode) builder;
  @override
  State<_EditorFocus> createState() => _EditorFocusState();
}

class _EditorFocusState extends State<_EditorFocus> {
  final node = FocusNode();
  @override
  void initState() {
    super.initState();
    if (widget.reveal) _reveal();
  }

  @override
  void didUpdateWidget(_EditorFocus oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reveal && !oldWidget.reveal) _reveal();
  }

  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !widget.reveal || !node.canRequestFocus) return;
    node.requestFocus();
    Scrollable.ensureVisible(context, alignment: .3);
  });

  @override
  void dispose() {
    node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(node);
}

class _EditText extends StatefulWidget {
  const _EditText({
    required this.focusNode,
    required this.text,
    required this.numeric,
    required this.decoration,
    required this.onChanged,
  });
  final FocusNode focusNode;
  final String text;
  final bool numeric;
  final InputDecoration decoration;
  final ValueChanged<String> onChanged;
  @override
  State<_EditText> createState() => _EditTextState();
}

class _EditTextState extends State<_EditText> {
  late final controller = TextEditingController(text: widget.text);

  @override
  void didUpdateWidget(_EditText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (controller.text == widget.text) return;
    final offset = controller.selection.extentOffset.clamp(
      0,
      widget.text.length,
    );
    controller.value = TextEditingValue(
      text: widget.text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextFormField(
    focusNode: widget.focusNode,
    keyboardType: widget.numeric
        ? const TextInputType.numberWithOptions(signed: true)
        : TextInputType.text,
    controller: controller,
    decoration: widget.decoration,
    onChanged: widget.onChanged,
  );
}
