import '../localization/message_resolver.dart';
import '../localization/ux_binding.dart';
import '../renderer/panel_renderer.dart' show CollectionRowSummary;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:jcore/jux.dart' as jux;
import 'package:material_ui/material_ui.dart';

import '../renderer/renderer_registry.dart';

part 'collection_carousel.dart';

/// Adaptive collection view body.
///
/// Renders collection records using List, Grid, Table, or Carousel layout based on
/// the provided CollectionLayoutResolution.
class CollectionViewBody extends StatefulWidget {
  const CollectionViewBody({
    super.key,
    required this.panel,
    required this.rows,
    required this.selectedId,
    required this.onSelectRow,
    required this.registry,
    required this.resolution,
    this.rowSummaries = const {},
    this.legacy = false,
    this.verticalScroll = true,
  });

  final bool legacy;
  final bool verticalScroll;
  final jux.PanelDef panel;
  final List<Map<String, dynamic>> rows;
  final Object? selectedId;
  final void Function(Object id) onSelectRow;
  final RendererRegistry registry;

  /// Layout resolution (mode, minimumBodyWidth, gridColumns).
  final jux.CollectionLayoutResolution resolution;
  final Map<Object, CollectionRowSummary> rowSummaries;

  @override
  State<CollectionViewBody> createState() => _CollectionViewBodyState();
}

class _CollectionViewBodyState extends State<CollectionViewBody> {
  ScrollPhysics? get _verticalPhysics =>
      widget.verticalScroll ? null : const NeverScrollableScrollPhysics();
  final _tokens = <Object, String>{};
  jux.UxTargetPath? get _panel => UxBindingScope.maybeOf(context)?.target;
  jux.UxTargetPath? _path(Object id) => _panel?.append([
    'row',
    _tokens.putIfAbsent(id, () => 'r${_tokens.length + 1}'),
  ]);
  jux.UxTextReference _ref(jux.FieldBinding field) => field.textReference(
    panelKey: widget.panel.key,
    schemaRef: widget.panel.dataSchemaRef,
  );
  bool get _fitTable =>
      !widget.legacy &&
      widget.panel.collectionView?.tableHorizontalScroll == false;

  Widget _tableText(String value, {bool heading = false}) {
    if (_fitTable) {
      return Tooltip(
        message: value,
        excludeFromSemantics: true,
        child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis),
      );
    }
    return heading
        ? Text(value, maxLines: 1, overflow: TextOverflow.ellipsis)
        : Text(value);
  }

  Widget _header(jux.FieldBinding field) => Semantics(
    header: true,
    identifier: _panel?.append(['header', field.key]).encoded,
    child: _tableText(resolveName(context, _ref(field)), heading: true),
  );
  Widget _row(Map<String, dynamic> row, Widget child) {
    final id = row['i'] as Object;
    final summary = widget.rowSummaries[id];
    final label = summary == null
        ? [
            for (final f in widget.panel.fields)
              if (row[f.key] != null)
                '${resolveName(context, _ref(f))} ${row[f.key]}',
          ].join(', ')
        : '${row['n'] ?? row['name'] ?? id}, ${summary.topSemantics}, '
              '${row['c'] ?? ''}, ${summary.bottomSemantics}';
    return UxAction(
      key: ValueKey(('row', id)),
      target: _path(id),
      text: ResolvedText(
        name: label.isEmpty ? '${row['n'] ?? row['name'] ?? id}' : label,
      ),
      selected: widget.selectedId == id,
      onTap: () {
        if (mounted && widget.rows.any((r) => r['i'] == id)) {
          widget.onSelectRow(id);
        }
      },
      child: child,
    );
  }

  Widget _cell(Map<String, dynamic> row, jux.FieldBinding f, bool primary) {
    final id = row['i'] as Object;
    final path = _path(id)?.append(['cell', f.key]);
    final text = row[f.key]?.toString() ?? '';
    final child = InkWell(
      excludeFromSemantics: true,
      canRequestFocus: primary,
      onTap: () => widget.onSelectRow(id),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: widget.registry.render(
          RendererRole.control,
          'display',
          _tableText(text),
          binding: path == null
              ? null
              : UxBinding(target: path, textRef: _ref(f)),
        ),
      ),
    );
    return primary
        ? _row(row, child)
        : Semantics(
            identifier: path?.encoded,
            label: resolveName(context, _ref(f)),
            child: child,
          );
  }

  final _offsets = <int, ScrollController>{};
  ScrollController get _horizontal => _offsets.putIfAbsent(
    widget.resolution.mode,
    () => ScrollController(keepScrollOffset: false),
  );

  @override
  void dispose() {
    for (final controller in _offsets.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.rows.isEmpty) {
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

    if (widget.resolution.mode == jux.CollectionViewMode.list &&
        widget.rowSummaries.isNotEmpty) {
      return _buildTableCards();
    }

    // Render based on resolved mode
    return switch (widget.resolution.mode) {
      jux.CollectionViewMode.list => SingleChildScrollView(
        controller: _horizontal,
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: widget.resolution.minimumBodyWidth,
          child: _buildListView(),
        ),
      ),
      jux.CollectionViewMode.grid => _buildGridView(widget.resolution),
      jux.CollectionViewMode.carousel => _CollectionCarouselX(
        key: PageStorageKey((
          'carousel-selection',
          _panel?.encoded ?? widget.panel.key,
        )),
        rows: widget.rows,
        selectedId: widget.selectedId,
        itemBuilder: _carouselCard,
      ),
      jux.CollectionViewMode.table => _buildTableView(widget.resolution),
      _ => _buildListView(), // fallback
    };
  }

  Widget _cardValue(String value, String semantics) => Tooltip(
    message: semantics,
    child: Semantics(
      label: semantics,
      child: Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.end,
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ),
  );

  Widget _buildTableCards() => ListView.builder(
    physics: _verticalPhysics,
    padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
    itemCount: widget.rows.length,
    itemBuilder: (context, index) {
      final row = widget.rows[index];
      final id = row['i'] as Object;
      final name = row['n']?.toString() ?? row['name']?.toString() ?? '$id';
      final code = row['c']?.toString() ?? '';
      final summary =
          widget.rowSummaries[id] ??
          const CollectionRowSummary(
            topTrailing: '—',
            topSemantics: 'Column count unavailable',
            bottomTrailing: '—',
            bottomSemantics: 'ID type unknown',
          );
      final selected = widget.selectedId == id;
      final colors = Theme.of(context).colorScheme;
      return _row(
        row,
        Card(
          key: ValueKey(id),
          margin: const EdgeInsets.symmetric(vertical: 5),
          color: selected ? colors.secondaryContainer : colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: selected ? colors.primary : colors.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => widget.onSelectRow(id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _cardValue(
                          summary.topTrailing,
                          summary.topSemantics,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          code,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                fontFamily: 'monospace',
                                color: colors.onSurfaceVariant,
                              ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _cardValue(
                          summary.bottomTrailing,
                          summary.bottomSemantics,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  (String, String) _itemText(Map<String, dynamic> row) {
    final collection = widget.legacy ? null : widget.panel.collectionView;
    final titleField = collection?.titleField ?? 'n';
    final supporting = collection?.supportingFields ?? ['i'];
    final title = row[titleField] ?? row['name'] ?? row['i'];
    final subtitle = supporting
        .where((f) => f != titleField)
        .map((f) => row[f]?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .join(' • ');
    return (title.toString(), subtitle);
  }

  Widget _carouselCard(BuildContext context, int index) {
    final row = widget.rows[index];
    final id = row['i'] as Object;
    final selected = widget.selectedId == id;
    final (title, subtitle) = _itemText(row);
    final colors = Theme.of(context).colorScheme;
    return _row(
      row,
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Material(
          key: ValueKey(id),
          color: selected
              ? colors.primaryContainer
              : colors.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: selected ? colors.primary : colors.outlineVariant,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => widget.onSelectRow(id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    child: Row(
                      children: [
                        Expanded(
                          child: widget.registry.render(
                            RendererRole.control,
                            'display',
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: selected
                                    ? colors.onPrimaryContainer
                                    : null,
                              ),
                            ),
                          ),
                        ),
                        if (selected)
                          Icon(
                            Icons.check_circle,
                            size: 16,
                            color: colors.primary,
                          ),
                      ],
                    ),
                  ),
                  if (subtitle.isNotEmpty)
                    Flexible(
                      child: Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildListView() {
    return ListView.builder(
      physics: _verticalPhysics,
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: widget.rows.length,
      itemBuilder: (context, index) {
        final row = widget.rows[index];
        final id = row['i'] as Object;
        final (title, subtitle) = _itemText(row);
        return _row(
          row,
          ListTile(
            key: ValueKey(id),
            title: widget.registry.render(
              RendererRole.control,
              'display',
              Text(title),
            ),
            subtitle: subtitle.isNotEmpty ? Text(subtitle) : null,
            trailing: widget.selectedId == id ? const Icon(Icons.check) : null,
            selected: widget.selectedId == id,
            onTap: () => widget.onSelectRow(id),
          ),
        );
      },
    );
  }

  Widget _buildGridView(jux.CollectionLayoutResolution resolution) {
    final collectionView = widget.panel.collectionView!;
    final titleField = collectionView.titleField;
    final supportingFields = collectionView.supportingFields;
    final columns = resolution.gridColumns ?? 2;

    return SingleChildScrollView(
      controller: _horizontal,
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: resolution.minimumBodyWidth,
        child: GridView.builder(
          physics: _verticalPhysics,
          padding: const EdgeInsets.all(16),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisExtent: 64 + MediaQuery.textScalerOf(context).scale(48),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: widget.rows.length,
          itemBuilder: (context, index) {
            final row = widget.rows[index];
            final id = row['i'] as Object;
            final title =
                row[titleField]?.toString() ??
                row['name']?.toString() ??
                id.toString();
            final supporting = supportingFields
                .where((f) => f != titleField)
                .map((f) => row[f]?.toString() ?? '')
                .where((s) => s.isNotEmpty)
                .take(2)
                .toList();

            return _row(
              row,
              Card(
                key: ValueKey(id),
                color: widget.selectedId == id
                    ? Theme.of(context).colorScheme.secondaryContainer
                    : null,
                child: InkWell(
                  onTap: () => widget.onSelectRow(id),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                style: Theme.of(context).textTheme.titleMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (widget.selectedId == id)
                              const Icon(Icons.check, size: 16),
                          ],
                        ),
                        if (supporting.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            supporting.join(' • '),
                            style: Theme.of(context).textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildTableView(jux.CollectionLayoutResolution resolution) {
    // Both sections have the same vertical owner and fixed row heights.
    // Only the non-ID section moves horizontally.
    final fields = widget.panel.fields;
    final pinned = fields.length > 1 && fields.first.key == 'i';
    final columns = fields.skip(pinned ? 1 : 0);
    final fit = _fitTable;
    final height = 32 + MediaQuery.textScalerOf(context).scale(24);
    return LayoutBuilder(
      builder: (context, constraints) {
        final idWidth = pinned
            ? (constraints.maxWidth * .32).clamp(0.0, fit ? 96.0 : 150.0)
            : 0.0;
        // Leave room for text even when a forced Table has many columns.
        final spacing = fit
            ? ((constraints.maxWidth - idWidth) / columns.length * .12).clamp(
                0.0,
                12.0,
              )
            : null;
        final table = DataTable(
          showCheckboxColumn: false,
          headingRowHeight: height,
          dataRowMinHeight: height,
          dataRowMaxHeight: height,
          horizontalMargin: spacing == null ? null : spacing / 2,
          columnSpacing: spacing,
          columns: [
            for (final field in columns)
              DataColumn(
                columnWidth: fit ? const FlexColumnWidth() : null,
                label: fit ? Flexible(child: _header(field)) : _header(field),
              ),
          ],
          rows: [
            for (final row in widget.rows)
              DataRow(
                key: ValueKey(row['i']),
                selected: widget.selectedId == row['i'],
                cells: [
                  for (final field in columns)
                    DataCell(
                      _cell(row, field, !pinned && field == fields.first),
                    ),
                ],
              ),
          ],
        );
        return SingleChildScrollView(
          physics: _verticalPhysics,
          key: widget.legacy ? const ValueKey('collection-table-scroll') : null,
          padding: const EdgeInsets.only(bottom: 88),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (pinned)
                SizedBox(
                  width: idWidth,
                  child: Column(
                    children: [
                      SizedBox(
                        height: height,
                        child: Center(child: _header(fields.first)),
                      ),
                      for (final row in widget.rows)
                        SizedBox(
                          height: height,
                          child: _row(
                            row,
                            InkWell(
                              onTap: () =>
                                  widget.onSelectRow(row['i'] as Object),
                              child: Row(
                                children: [
                                  if (row['i'] == widget.selectedId)
                                    const Icon(Icons.check, size: 16),
                                  Expanded(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text('${row['i']}'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: fit
                    ? table
                    : SingleChildScrollView(
                        controller: _horizontal,
                        scrollDirection: Axis.horizontal,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minWidth: resolution.minimumBodyWidth - idWidth,
                          ),
                          child: table,
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
