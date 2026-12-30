import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:jcore/jux.dart';
import 'package:material_ui/material_ui.dart';

import '../layout/stacked_panels.dart';
import '../localization/message_resolver.dart';
import '../renderer/panel_renderer.dart';
import 'action_bar.dart';

/// A stacked collection uses its title row for the query and panel actions.
/// Editing the filter replaces the row without moving the data or footer.
class CompactCollectionTitle extends StatefulWidget {
  const CompactCollectionTitle({
    super.key,
    required this.view,
    required this.emit,
    required this.stack,
    required this.title,
  });

  final PanelView view;
  final ValueChanged<RendererEvent> emit;
  final StackedPanelScope stack;
  final Widget title;

  @override
  State<CompactCollectionTitle> createState() => _CompactCollectionTitleState();
}

class _CompactCollectionTitleState extends State<CompactCollectionTitle> {
  bool _filtering = false;

  void _closeFilter() => setState(() => _filtering = false);

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final query = view.collectionPage!.query;
    if (_filtering) {
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): _closeFilter,
        },
        child: Row(
          children: [
            Expanded(
              child: _Filter(
                panel: view.key,
                value: query.filter,
                onChanged: (text) =>
                    widget.emit(ChangeCollection(query.withFilter(text))),
                onClose: _closeFilter,
              ),
            ),
            IconButton(
              key: ValueKey('${view.key}-close-filter'),
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: _closeFilter,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      );
    }

    final color = Theme.of(context).colorScheme.primary;
    final expanded = widget.stack.expanded;
    final filter = resolveSharedMessage(
      context,
      'collection.filter',
      fallback: 'Filter',
    );
    final filtered = query.filter.trim().isNotEmpty;
    final leading = collectionLeadingActions(context, view, widget.emit);
    final refresh = view.collectionRefresh;
    final fixedWidth = 48.0 * (leading.length + 1); // Includes Expand.
    final behavior = ScrollConfiguration.of(context);
    return LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          Expanded(child: widget.title),
          ...leading,
          // Preserve the title and at least one scrollable target at narrow widths.
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.min(
                math.max(0, box.maxWidth - fixedWidth),
                math.max(48, box.maxWidth - fixedWidth - 100),
              ),
            ),
            child: ScrollConfiguration(
              behavior: behavior.copyWith(
                dragDevices: {...behavior.dragDevices, PointerDeviceKind.mouse},
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                primary: false,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 48,
                      child: IconButton(
                        key: ValueKey('${view.key}-open-filter'),
                        tooltip: filtered
                            ? '$filter · ${query.filter}'
                            : filter,
                        color: color,
                        icon: Badge(
                          isLabelVisible: filtered,
                          child: const Icon(Icons.filter_list, size: 20),
                        ),
                        onPressed: () => setState(() => _filtering = true),
                      ),
                    ),
                    SizedBox(
                      width: 48,
                      child: _Sort(
                        view: view,
                        query: query,
                        emit: widget.emit,
                        compact: true,
                      ),
                    ),
                    for (final action in view.actionBar)
                      if (action != view.back && action != refresh)
                        actionIconButton(
                          context,
                          view,
                          action,
                          widget.emit,
                          color: color,
                        ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            width: 48,
            child: IconButton(
              key: ValueKey('${view.key}-expand'),
              tooltip: expanded
                  ? resolveSharedMessage(
                      context,
                      'collection.restore',
                      fallback: 'Restore split',
                    )
                  : resolveSharedMessage(
                      context,
                      'collection.expand',
                      fallback: 'Expand collection',
                    ),
              onPressed: widget.stack.toggle,
              color: color,
              icon: Icon(
                expanded ? Icons.close_fullscreen : Icons.open_in_full,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Keep both controls outside the rows' vertical and horizontal viewports.
class CollectionControls extends StatelessWidget {
  const CollectionControls({
    super.key,
    required this.view,
    required this.emit,
    required this.rightInset,
    this.compact = false,
    required this.child,
  });

  final PanelView view;
  final ValueChanged<RendererEvent> emit;
  final double rightInset;
  final bool compact;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final page = view.collectionPage;
    if (page == null) return child;
    final query = page.query;
    final material = MaterialLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final range = material.pageRowsInfoTitle(
      page.total == 0 ? 0 : page.start + 1,
      page.end,
      page.total,
      false,
    );
    final line = BorderSide(color: colors.outlineVariant);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!compact)
          Container(
            key: ValueKey('${view.key}-filter-bar'),
            decoration: BoxDecoration(border: Border(bottom: line)),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            height: 52,
            child: Row(
              children: [
                Expanded(
                  child: _Filter(
                    key: ValueKey((view.key, view.parentId)),
                    panel: view.key,
                    value: query.filter,
                    onChanged: (text) =>
                        emit(ChangeCollection(query.withFilter(text))),
                  ),
                ),
                _Sort(view: view, query: query, emit: emit),
              ],
            ),
          ),
        Expanded(child: child),
      ],
    );
    // With a soft keyboard, only the content above the pager may scroll.
    final minimum = compact ? 48.0 : 100.0;
    return LayoutBuilder(
      builder: (context, box) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: box.maxHeight >= minimum + 48
                ? content
                : SingleChildScrollView(
                    primary: false,
                    child: SizedBox(height: minimum, child: content),
                  ),
          ),
          Container(
            key: ValueKey('${view.key}-pagination'),
            decoration: BoxDecoration(border: Border(top: line)),
            height: math.min(48, box.maxHeight),
            padding: EdgeInsets.only(
              left: view.showFirstLastPageButtons ? 4 : 12,
              right: rightInset + 4,
            ),
            child: _Pagination(
              panel: view.key,
              page: page,
              range: range,
              showFirstLast: view.showFirstLastPageButtons,
              onPage: (index) => emit(ChangeCollection(query.atPage(index))),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pagination extends StatelessWidget {
  const _Pagination({
    required this.panel,
    required this.page,
    required this.range,
    required this.showFirstLast,
    required this.onPage,
  });

  final String panel, range;
  final CollectionPage page;
  final bool showFirstLast;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    final material = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final current = page.query.page;
    final count = Tooltip(
      message: range,
      excludeFromSemantics: true,
      child: Text(
        range,
        textAlign: showFirstLast ? TextAlign.center : TextAlign.start,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall,
      ),
    );

    return LayoutBuilder(
      builder: (context, box) {
        // Keep room for the count when the FAB overlaps a narrow panel.
        final width = showFirstLast
            ? (box.maxWidth / 5).clamp(0.0, 48.0)
            : null;
        Widget button(String name, IconData icon, String tooltip, int target) {
          final enabled =
              target >= 0 && target <= page.lastPage && target != current;
          return SizedBox(
            width: width,
            child: IconButton(
              key: ValueKey('$panel-page-$name'),
              tooltip: tooltip,
              icon: Icon(icon, size: showFirstLast ? 20 : null),
              color: showFirstLast ? theme.colorScheme.primary : null,
              onPressed: enabled ? () => onPage(target) : null,
            ),
          );
        }

        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (showFirstLast)
              button('first', Icons.first_page, material.firstPageTooltip, 0)
            else
              Expanded(child: count),
            button(
              'previous',
              Icons.chevron_left,
              material.previousPageTooltip,
              current - 1,
            ),
            if (showFirstLast) Flexible(child: count),
            button(
              'next',
              Icons.chevron_right,
              material.nextPageTooltip,
              current + 1,
            ),
            if (showFirstLast)
              button(
                'last',
                Icons.last_page,
                material.lastPageTooltip,
                page.lastPage,
              ),
          ],
        );
      },
    );
  }
}

class _Filter extends StatefulWidget {
  const _Filter({
    super.key,
    required this.panel,
    required this.value,
    required this.onChanged,
    this.onClose,
  });
  final String panel, value;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClose;

  @override
  State<_Filter> createState() => _FilterState();
}

class _FilterState extends State<_Filter> {
  late final controller = TextEditingController(text: widget.value);
  final focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    // The pointer that opens the inline field also activates the panel.
    // Request focus after the panel has processed that activation.
    if (widget.onClose != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) focusNode.requestFocus();
      });
    }
  }

  @override
  void didUpdateWidget(_Filter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (controller.text != widget.value) controller.text = widget.value;
  }

  @override
  void dispose() {
    focusNode.dispose();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    key: ValueKey('${widget.panel}-filter'),
    controller: controller,
    onChanged: widget.onChanged,
    focusNode: focusNode,
    onSubmitted: widget.onClose == null ? null : (_) => widget.onClose!(),
    textInputAction: TextInputAction.search,
    style: Theme.of(context).textTheme.bodyMedium,
    decoration: InputDecoration(
      hintText: resolveSharedMessage(
        context,
        'collection.filter',
        fallback: 'Filter',
      ),
      isDense: true,
      filled: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide.none,
      ),
      prefixIcon: const Icon(Icons.filter_list, size: 18),
      suffixIcon: widget.value.isEmpty
          ? null
          : IconButton(
              key: ValueKey('${widget.panel}-clear-filter'),
              icon: const Icon(Icons.clear, size: 18),
              tooltip: resolveSharedMessage(
                context,
                'collection.clearFilter',
                fallback: 'Clear filter',
              ),
              onPressed: () {
                controller.clear();
                if (widget.onClose != null) focusNode.requestFocus();
                widget.onChanged('');
              },
            ),
    ),
  );
}

class _Sort extends StatelessWidget {
  const _Sort({
    required this.view,
    required this.query,
    required this.emit,
    this.compact = false,
  });
  final bool compact;
  final PanelView view;
  final CollectionQuery query;
  final ValueChanged<RendererEvent> emit;

  @override
  Widget build(BuildContext context) {
    final panel = view.definition;
    final fields = {
      for (final field in panel.fields)
        field.key: resolveName(
          context,
          field.textReference(
            panelKey: panel.key,
            schemaRef: panel.dataSchemaRef,
          ),
        ),
    };
    final sort = resolveSharedMessage(
      context,
      'collection.sort',
      fallback: 'Sort',
    );
    final ascending = resolveSharedMessage(
      context,
      'collection.ascending',
      fallback: 'Ascending',
    );
    final descending = resolveSharedMessage(
      context,
      'collection.descending',
      fallback: 'Descending',
    );
    final selected = fields[query.sortBy];
    final hint = selected == null
        ? sort
        : '$selected · ${query.descending ? descending : ascending}';
    final icon = selected == null
        ? Icons.sort
        : query.descending
        ? Icons.arrow_downward
        : Icons.arrow_upward;
    return PopupMenuButton<CollectionQuery>(
      key: ValueKey('${view.key}-sort'),
      tooltip: hint,
      position: PopupMenuPosition.under,
      onSelected: (next) => emit(ChangeCollection(next)),
      itemBuilder: (context) => [
        CheckedPopupMenuItem(
          key: ValueKey('${view.key}-sort-default'),
          value: query.withSort(null),
          checked: selected == null,
          child: Text(
            resolveSharedMessage(
              context,
              'collection.defaultOrder',
              fallback: 'Default order',
            ),
          ),
        ),
        for (final field in fields.entries)
          for (final desc in [false, true])
            CheckedPopupMenuItem(
              key: ValueKey(
                '${view.key}-sort-${field.key}-${desc ? "desc" : "asc"}',
              ),
              checked: query.sortBy == field.key && query.descending == desc,
              value: query.withSort(field.key, descending: desc),
              child: Text('${field.value} · ${desc ? descending : ascending}'),
            ),
      ],
      icon: compact
          ? Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary)
          : null,
      child: compact
          ? null
          : Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 18),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 96),
                    child: Text(
                      selected ?? sort,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
