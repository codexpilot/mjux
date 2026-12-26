import 'package:jcore/jux.dart';
import 'package:material_ui/material_ui.dart';

import '../localization/message_resolver.dart';
import '../renderer/panel_renderer.dart';

/// Keep both controls outside the rows' vertical and horizontal viewports.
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
    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
        Container(
          key: ValueKey('${view.key}-pagination'),
          decoration: BoxDecoration(border: Border(top: line)),
          height: 48,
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
    );
    // A soft keyboard can leave less than one row below the fixed bars.
    return LayoutBuilder(
      builder: (context, box) => box.maxHeight >= 148
          ? controls
          : SingleChildScrollView(
              primary: false,
              child: SizedBox(height: 148, child: controls),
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
  });
  final String panel, value;
  final ValueChanged<String> onChanged;

  @override
  State<_Filter> createState() => _FilterState();
}

class _FilterState extends State<_Filter> {
  late final controller = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(_Filter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (controller.text != widget.value) controller.text = widget.value;
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    key: ValueKey('${widget.panel}-filter'),
    controller: controller,
    onChanged: widget.onChanged,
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
                widget.onChanged('');
              },
            ),
    ),
  );
}

class _Sort extends StatelessWidget {
  const _Sort({required this.view, required this.query, required this.emit});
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
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected == null
                  ? Icons.sort
                  : query.descending
                  ? Icons.arrow_downward
                  : Icons.arrow_upward,
              size: 18,
            ),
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
