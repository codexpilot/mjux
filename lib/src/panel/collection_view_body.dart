import 'package:jcore/jux.dart' as jux;
import 'package:material_ui/material_ui.dart';

import '../renderer/renderer_registry.dart';

/// Adaptive collection view body with three rendering modes.
///
/// Renders collection records using List, Grid, or Table layout based on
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
  });

  final jux.PanelDef panel;
  final List<Map<String, dynamic>> rows;
  final Object? selectedId;
  final void Function(Object id) onSelectRow;
  final RendererRegistry registry;

  /// Layout resolution (mode, minimumBodyWidth, gridColumns).
  final jux.CollectionLayoutResolution resolution;

  @override
  State<CollectionViewBody> createState() => _CollectionViewBodyState();
}

class _CollectionViewBodyState extends State<CollectionViewBody> {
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
      return const Center(child: Text('No records'));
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
      jux.CollectionViewMode.table => _buildTableView(widget.resolution),
      _ => _buildListView(), // fallback
    };
  }

  Widget _buildListView() {
    final collectionView = widget.panel.collectionView;
    final titleField = collectionView?.titleField ?? 'n';
    final supportingFields = collectionView?.supportingFields ?? ['i'];

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: widget.rows.length,
      itemBuilder: (context, index) {
        final row = widget.rows[index];
        final id = row['i'] as Object;
        final title = row[titleField]?.toString() ?? id.toString();
        final subtitle = supportingFields
            .where((f) => f != titleField)
            .map((f) => row[f]?.toString() ?? '')
            .where((s) => s.isNotEmpty)
            .join(' • ');

        return ListTile(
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
            final title = row[titleField]?.toString() ?? id.toString();
            final supporting = supportingFields
                .where((f) => f != titleField)
                .map((f) => row[f]?.toString() ?? '')
                .where((s) => s.isNotEmpty)
                .take(2)
                .toList();

            return Card(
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
    final height = 32 + MediaQuery.textScalerOf(context).scale(24);
    return LayoutBuilder(
      builder: (context, constraints) {
        final idWidth = pinned
            ? (constraints.maxWidth * .32).clamp(0.0, 150.0)
            : 0.0;
        return SingleChildScrollView(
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
                        child: Center(child: Text(fields.first.label)),
                      ),
                      for (final row in widget.rows)
                        SizedBox(
                          height: height,
                          child: InkWell(
                            onTap: () => widget.onSelectRow(row['i'] as Object),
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
                    ],
                  ),
                ),
              Expanded(
                child: SingleChildScrollView(
                  controller: _horizontal,
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: resolution.minimumBodyWidth - idWidth,
                    ),
                    child: DataTable(
                      showCheckboxColumn: false,
                      headingRowHeight: height,
                      dataRowMinHeight: height,
                      dataRowMaxHeight: height,
                      columns: [
                        for (final field in columns)
                          DataColumn(label: Text(field.label)),
                      ],
                      rows: [
                        for (final row in widget.rows)
                          DataRow(
                            key: ValueKey(row['i']),
                            selected: widget.selectedId == row['i'],
                            onSelectChanged: (_) =>
                                widget.onSelectRow(row['i'] as Object),
                            cells: [
                              for (final field in columns)
                                DataCell(
                                  Text(row[field.key]?.toString() ?? ''),
                                ),
                            ],
                          ),
                      ],
                    ),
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
