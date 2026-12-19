import 'package:jcore/jux.dart' as jux;
import 'package:material_ui/material_ui.dart';

import '../renderer/renderer_registry.dart';

/// Adaptive collection view body with three rendering modes.
///
/// Renders collection records using List, Grid, or Table layout based on
/// available width, CollectionView definition, and user preference.
class CollectionViewBody extends StatefulWidget {
  const CollectionViewBody({
    super.key,
    required this.panel,
    required this.rows,
    required this.selectedId,
    required this.onSelectRow,
    required this.registry,
    this.viewPreference,
    this.onViewPreferenceChanged,
  });

  final jux.PanelDef panel;
  final List<Map<String, dynamic>> rows;
  final Object? selectedId;
  final void Function(Object id) onSelectRow;
  final RendererRegistry registry;

  /// Current view preference ('auto', 1, 2, or 3).
  final Object? viewPreference;

  /// Called when user changes view preference.
  final void Function(Object preference)? onViewPreferenceChanged;

  @override
  State<CollectionViewBody> createState() => _CollectionViewBodyState();
}

class _CollectionViewBodyState extends State<CollectionViewBody> {
  final _layoutResolver = jux.CollectionLayoutResolver();
  final _horizontalScrollController = ScrollController();

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    super.dispose();
  }

  jux.CollectionLayoutResolution _resolveLayout(double availableWidth) {
    final collectionView = widget.panel.collectionView;
    if (collectionView == null) {
      // Fallback: default to List mode
      return jux.CollectionLayoutResolution(mode: 1, minimumBodyWidth: 0);
    }

    // Use bar span for layout calculation (default 100dp per bar)
    const barSpan = 100.0;

    // Get preference: use widget preference or default from collectionView
    final preference = widget.viewPreference ?? collectionView.defaultMode;

    return _layoutResolver.resolve(
      visibleWidth: availableWidth,
      barSpan: barSpan,
      allowedModes: collectionView.modes,
      preference: preference,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.rows.isEmpty) {
      return const Center(child: Text('No records'));
    }

    final collectionView = widget.panel.collectionView;

    // If no collectionView, use default List rendering
    if (collectionView == null) {
      return _buildListView();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final resolution = _resolveLayout(constraints.maxWidth);
        final canChangeView = collectionView.modes.length > 1 &&
            widget.onViewPreferenceChanged != null;

        return Column(
          children: [
            if (canChangeView) _buildViewSelector(resolution),
            Expanded(
              child: switch (resolution.mode) {
                jux.CollectionViewMode.list => _buildListView(),
                jux.CollectionViewMode.grid => _buildGridView(resolution),
                jux.CollectionViewMode.table => _buildTableView(resolution),
                _ => _buildListView(), // fallback
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildViewSelector(jux.CollectionLayoutResolution resolution) {
    final collectionView = widget.panel.collectionView!;
    final currentMode = resolution.mode;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          SegmentedButton<Object>(
            segments: [
              if (collectionView.modes.contains(jux.CollectionViewMode.list))
                ButtonSegment<Object>(
                  value: jux.CollectionViewMode.list,
                  icon: const Icon(Icons.view_list, size: 18),
                  label: const Text('List'),
                ),
              if (collectionView.modes.contains(jux.CollectionViewMode.grid))
                ButtonSegment<Object>(
                  value: jux.CollectionViewMode.grid,
                  icon: const Icon(Icons.grid_view, size: 18),
                  label: const Text('Grid'),
                ),
              if (collectionView.modes.contains(jux.CollectionViewMode.table))
                ButtonSegment<Object>(
                  value: jux.CollectionViewMode.table,
                  icon: const Icon(Icons.table_chart, size: 18),
                  label: const Text('Table'),
                ),
            ],
            selected: {currentMode},
            onSelectionChanged: (selected) {
              if (selected.isNotEmpty) {
                widget.onViewPreferenceChanged?.call(selected.first);
              }
            },
          ),
        ],
      ),
    );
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
    );
  }
}
