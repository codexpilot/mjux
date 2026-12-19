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
  final _horizontalScrollController = ScrollController();

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.rows.isEmpty) {
      return const Center(child: Text('No records'));
    }

    // Render based on resolved mode
    return switch (widget.resolution.mode) {
      jux.CollectionViewMode.list => _buildListView(),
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
      controller: _horizontalScrollController,
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: resolution.minimumBodyWidth,
        child: GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            childAspectRatio: 2.0,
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
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 88),
      child: SingleChildScrollView(
        controller: _horizontalScrollController,
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: resolution.minimumBodyWidth,
          child: DataTable(
            columns: [
              for (final field in widget.panel.fields)
                DataColumn(label: Text(field.label)),
            ],
            rows: [
              for (final row in widget.rows)
                DataRow(
                  key: ValueKey(row['i']),
                  selected: widget.selectedId == row['i'],
                  onSelectChanged: (_) => widget.onSelectRow(row['i'] as Object),
                  cells: [
                    for (final field in widget.panel.fields)
                      DataCell(Text(row[field.key]?.toString() ?? '')),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
