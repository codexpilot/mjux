/// Panel builders for JCore UIX types.
library;

import 'package:material_ui/material_ui.dart';
import 'package:jcore/jux.dart' as jux;
import 'panel_top_bar.dart';
import 'panel_toolbar.dart';

/// Registry of panel builders by UIX ID.
class PanelBuilderRegistry {
  static final _builders = <int, PanelBuilder>{};

  /// Register a builder for a UIX type.
  static void register(int uixId, PanelBuilder builder) {
    _builders[uixId] = builder;
  }

  /// Get a builder for a UIX type.
  static PanelBuilder? get(int uixId) => _builders[uixId];

  /// Build a panel widget for a partial view definition.
  static Widget build(
    BuildContext context,
    jux.PanelDef viewDef,
    jux.ViewModel viewModel,
  ) {
    final builder = get(viewDef.uix.i);
    if (builder == null) {
      return Center(
        child: Text('No builder registered for UIX ${viewDef.uix.code}'),
      );
    }
    return builder(context, viewDef, viewModel);
  }
}

/// Builder function for a panel.
typedef PanelBuilder = Widget Function(
  BuildContext context,
  jux.PanelDef viewDef,
  jux.ViewModel viewModel,
);

/// Collection panel builder with actual data binding.
Widget buildCollectionPanel(
  BuildContext context,
  jux.PanelDef viewDef,
  jux.ViewModel viewModel, {
  VoidCallback? onRefresh,
  void Function(Map<String, dynamic>)? onSelectRow,
  VoidCallback? onCreate,
  EdgeInsets cornerOffsets = EdgeInsets.zero,
  bool showBack = false,
  VoidCallback? onBack,
}) {
  // For collection, we expect a list of records
  final records = viewModel is jux.ComposedViewModel
      ? (viewModel as dynamic).records as List<Map<String, dynamic>>? ?? []
      : <Map<String, dynamic>>[];

  // Map command callbacks
  void handleCommand(String commandCode) {
    switch (commandCode) {
      case 'refresh':
        onRefresh?.call();
        break;
      case 'create':
        onCreate?.call();
        break;
    }
  }

  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // Panel Top Bar - 60dp with title and corner offsets
      PanelTopBar(
        title: viewDef.title,
        cornerOffsets: cornerOffsets,
      ),
      const Divider(height: 1),

      // Panel Toolbar - 60dp with Back and commands
      PanelToolbar(
        commands: viewDef.commands,
        showBack: showBack,
        onBack: onBack,
        onCommand: handleCommand,
      ),
      const Divider(height: 1),

      // Panel Body - scrollable content
      Expanded(
        child: viewModel.isLoading
            ? const Center(child: CircularProgressIndicator())
            : viewModel.hasError
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Error: ${viewModel.errorMessage}'),
                        const SizedBox(height: 8),
                        ElevatedButton(
                          onPressed: onRefresh,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : records.isEmpty
                    ? const Center(child: Text('No records'))
                    : ListView.builder(
                        itemCount: records.length,
                        itemBuilder: (context, index) {
                          final record = records[index];
                          // Find display name field: try 'n' (ModelX), then 'name',
                          // or fall back to second field (first after ID)
                          final nameField = viewDef.fields.firstWhere(
                            (f) => f.key == 'n' || f.key == 'name',
                            orElse: () => viewDef.fields.length > 1
                                ? viewDef.fields[1]
                                : viewDef.fields.first,
                          );

                          return ListTile(
                            title: Text(record[nameField.key]?.toString() ?? 'Unknown'),
                            subtitle: viewDef.fields.length > 1
                                ? Text('ID: ${record['i']}')
                                : null,
                            onTap: onSelectRow != null
                                ? () => onSelectRow(record)
                                : null,
                          );
                        },
                      ),
      ),
    ],
  );
}

/// Inspection panel builder with actual data binding.
Widget buildInspectionPanel(
  BuildContext context,
  jux.PanelDef viewDef,
  jux.ViewModel viewModel, {
  VoidCallback? onEdit,
  VoidCallback? onBack,
  EdgeInsets cornerOffsets = EdgeInsets.zero,
  bool showBack = false,
}) {
  final selectedRecord = viewModel is jux.ComposedViewModel
      ? viewModel.selectedRecord
      : null;

  // Map command callbacks
  void handleCommand(String commandCode) {
    switch (commandCode) {
      case 'edit':
        onEdit?.call();
        break;
      case 'back':
        onBack?.call();
        break;
    }
  }

  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // Panel Top Bar - 60dp with title and corner offsets
      PanelTopBar(
        title: viewDef.title,
        cornerOffsets: cornerOffsets,
      ),
      const Divider(height: 1),

      // Panel Toolbar - 60dp with Back and commands
      PanelToolbar(
        commands: viewDef.commands,
        showBack: showBack,
        onBack: onBack,
        onCommand: handleCommand,
      ),
      const Divider(height: 1),

      // Panel Body - scrollable content
      Expanded(
        child: selectedRecord == null
            ? const Center(child: Text('No record selected'))
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final field in viewDef.fields)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              field.label,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              selectedRecord[field.key]?.toString() ?? '-',
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
      ),
    ],
  );
}

/// Form panel builder with actual data binding.
Widget buildFormPanel(
  BuildContext context,
  jux.PanelDef viewDef,
  jux.ViewModel viewModel, {
  void Function(String, dynamic)? onFieldChanged,
  VoidCallback? onSave,
  VoidCallback? onCancel,
  VoidCallback? onBack,
  EdgeInsets cornerOffsets = EdgeInsets.zero,
  bool showBack = false,
}) {
  final draftRecord = viewModel is jux.ComposedViewModel
      ? viewModel.draftRecord
      : null;

  final selectedRecord = viewModel is jux.ComposedViewModel
      ? viewModel.selectedRecord
      : null;

  final record = draftRecord ?? selectedRecord;

  // Map command callbacks
  void handleCommand(String commandCode) {
    switch (commandCode) {
      case 'save':
        onSave?.call();
        break;
      case 'cancel':
        onCancel?.call();
        break;
      case 'back':
        onBack?.call();
        break;
    }
  }

  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // Panel Top Bar - 60dp with title and corner offsets
      PanelTopBar(
        title: viewDef.title,
        cornerOffsets: cornerOffsets,
      ),
      const Divider(height: 1),

      // Panel Toolbar - 60dp with Back and commands
      PanelToolbar(
        commands: viewDef.commands,
        showBack: showBack,
        onBack: onBack,
        onCommand: handleCommand,
      ),
      const Divider(height: 1),

      // Panel Body - scrollable form content
      Expanded(
        child: record == null
            ? const Center(child: Text('No record selected'))
            : SingleChildScrollView(
                key: ValueKey(record['i']), // Force rebuild when record changes
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final field in viewDef.fields)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: TextFormField(
                          initialValue: record[field.key]?.toString() ?? '',
                          decoration: InputDecoration(
                            labelText: field.label,
                            border: const OutlineInputBorder(),
                          ),
                          readOnly: field.readOnly,
                          onChanged: field.readOnly
                              ? null
                              : (value) {
                                  if (viewModel is jux.ComposedViewModel) {
                                    viewModel.updateDraft(field.key, value);
                                  }
                                },
                        ),
                      ),
                  ],
                ),
              ),
      ),
    ],
  );
}

/// Register default builders.
void registerDefaultBuilders() {
  PanelBuilderRegistry.register(
    jux.UIX.collectionPanel.i,
    buildCollectionPanel,
  );
  PanelBuilderRegistry.register(
    jux.UIX.inspectionPanel.i,
    buildInspectionPanel,
  );
  PanelBuilderRegistry.register(
    jux.UIX.formPanel.i,
    buildFormPanel,
  );
}
