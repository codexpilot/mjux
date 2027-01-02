import 'dart:math' as math;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:jcore/jux.dart';
import 'package:material_ui/material_ui.dart';

import '../localization/message_resolver.dart';
import '../renderer/panel_renderer.dart';

/// Search uses all declared fields. Filter adds a field scope and sorting.
/// Both editors use the placement's existing page query.
class CollectionQueryEditor extends StatelessWidget {
  const CollectionQueryEditor({
    super.key,
    required this.view,
    required this.emit,
    required this.filtering,
    required this.onClose,
  });

  final PanelView view;
  final ValueChanged<RendererEvent> emit;
  final bool filtering;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final query = view.collectionPage!.query;
    final panel = view.definition;
    final fields = <String, String>{
      for (final f in panel.fields)
        f.key: resolveName(
          context,
          f.textReference(panelKey: panel.key, schemaRef: panel.dataSchemaRef),
        ),
    };
    final choices = {
      '': resolveSharedMessage(
        context,
        'collection.allFields',
        fallback: 'All fields',
      ),
      ...fields,
    };
    final field = query.filterField ?? '';
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): onClose},
      child: Row(
        children: [
          if (filtering)
            PopupMenuButton<String>(
              key: ValueKey('${view.key}-filter-field'),
              tooltip: choices[field],
              icon: Icon(
                field.isEmpty ? Icons.filter_list : Icons.filter_alt,
                size: 20,
              ),
              position: PopupMenuPosition.under,
              onSelected: (key) => emit(
                ChangeCollection(query.forField(key.isEmpty ? null : key)),
              ),
              itemBuilder: (_) => [
                for (final entry in choices.entries)
                  CheckedPopupMenuItem(
                    key: ValueKey('${view.key}-filter-field-${entry.key}'),
                    value: entry.key,
                    checked: field == entry.key,
                    child: Text(entry.value),
                  ),
              ],
            ),
          Expanded(
            child: _Filter(
              panel: view.key,
              value: query.filter,
              hint: filtering
                  ? field.isEmpty
                        ? resolveSharedMessage(
                            context,
                            'collection.filter',
                            fallback: 'Filter',
                          )
                        : fields[field]!
                  : resolveSharedMessage(
                      context,
                      'collection.search',
                      fallback: 'Search',
                    ),
              searching: !filtering,
              onChanged: (text) =>
                  emit(ChangeCollection(query.withFilter(text))),
              onClose: onClose,
            ),
          ),
          if (filtering)
            _Sort(view: view, query: query, emit: emit, fields: fields),
          IconButton(
            key: ValueKey('${view.key}-close-filter'),
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: onClose,
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }
}

/// Keep the pager outside the rows' vertical and horizontal viewports.
class CollectionControls extends StatelessWidget {
  const CollectionControls({
    super.key,
    required this.view,
    required this.emit,
    required this.rightInset,
    required this.child,
  });

  final PanelView view;
  final ValueChanged<RendererEvent> emit;
  final double rightInset;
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
    return LayoutBuilder(
      builder: (context, box) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: child),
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
    required this.panel,
    required this.value,
    required this.onChanged,
    required this.hint,
    required this.searching,
    required this.onClose,
  });
  final String panel, value;
  final ValueChanged<String> onChanged;
  final String hint;
  final bool searching;
  final VoidCallback onClose;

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) focusNode.requestFocus();
    });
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
    onSubmitted: (_) => widget.onClose(),
    textInputAction: TextInputAction.search,
    style: Theme.of(context).textTheme.bodyMedium,
    decoration: InputDecoration(
      hintText: widget.hint,
      isDense: true,
      filled: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide.none,
      ),
      prefixIcon: widget.searching ? const Icon(Icons.search, size: 18) : null,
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
                focusNode.requestFocus();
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
    required this.fields,
  });
  final PanelView view;
  final CollectionQuery query;
  final ValueChanged<RendererEvent> emit;
  final Map<String, String> fields;

  @override
  Widget build(BuildContext context) {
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
      icon: Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
    );
  }
}
