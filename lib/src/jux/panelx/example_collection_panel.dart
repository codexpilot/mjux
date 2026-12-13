/// Example collection panel demonstrating AbstractRenderer usage.
///
/// This panel shows how to:
/// - Mix AbstractRenderer into a State class
/// - Enroll/unroll in lifecycle methods
/// - Handle state changes with setState()
/// - React to user interactions by notifying StateRouter
///
/// Usage:
/// ```dart
/// final router = StateRouter();
/// final controller = SurfaceController(
///   router: router,
///   handle: router.register('surface', {}),
///   dbContext: dbContext,
///   modelId: 104,
/// );
///
/// ExampleCollectionPanel(
///   router: router,
///   handle: controller.handle,
/// )
/// ```
library;

import 'package:flutter/material.dart';
import 'package:jcore/jux.dart';
import 'package:mjux/mjux.dart';

/// Example panel showing a collection of records with selection.
///
/// Demonstrates AbstractRenderer mixin pattern for reactive UI updates
/// from StateRouter notifications.
class ExampleCollectionPanel extends StatefulWidget {
  const ExampleCollectionPanel({
    super.key,
    required this.router,
    required this.handle,
    this.title = 'Collection',
    this.emptyMessage = 'No records',
  });

  final StateRouter router;
  final StateHandle handle;
  final String title;
  final String emptyMessage;

  @override
  State<ExampleCollectionPanel> createState() =>
      _ExampleCollectionPanelState();
}

class _ExampleCollectionPanelState extends State<ExampleCollectionPanel>
    with AbstractRenderer {
  // Local state from StateRouter notifications
  String? _selectedRecordId;
  List<Map<String, dynamic>> _records = [];
  bool _isLoading = false;
  String? _errorMessage;
  bool _hasChanges = false;

  @override
  void initState() {
    super.initState();
    enrollRenderer(widget.router, widget.handle);
  }

  @override
  void dispose() {
    disposeRenderer();
    super.dispose();
  }

  @override
  void onInitialState(Map<String, dynamic> state) {
    // Load initial state without triggering rebuild
    _selectedRecordId = state['selectedRecordId'] as String?;
    _records = (state['records'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    _isLoading = state['isLoading'] as bool? ?? false;
    _errorMessage = state['errorMessage'] as String?;
    _hasChanges = state['hasChanges'] as bool? ?? false;
  }

  @override
  void onStateChange(Map<String, dynamic> changes) {
    setState(() {
      if (changes.containsKey('selectedRecordId')) {
        _selectedRecordId = changes['selectedRecordId'] as String?;
      }
      if (changes.containsKey('records')) {
        _records =
            (changes['records'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      }
      if (changes.containsKey('isLoading')) {
        _isLoading = changes['isLoading'] as bool? ?? false;
      }
      if (changes.containsKey('errorMessage')) {
        _errorMessage = changes['errorMessage'] as String?;
      }
      if (changes.containsKey('hasChanges')) {
        _hasChanges = changes['hasChanges'] as bool? ?? false;
      }
    });
  }

  void _handleRecordTap(String recordId) {
    // Notify StateRouter of selection change
    // The controller will receive this and update its state
    widget.router.notify(widget.handle, {
      'selectedRecordId': recordId,
    });
  }

  void _handleRefresh() {
    widget.router.notify(widget.handle, {
      'action': 'refresh',
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Header with title and status indicators
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            border: Border(
              bottom: BorderSide(
                color: Theme.of(context).dividerColor,
              ),
            ),
          ),
          child: Row(
            children: [
              Text(
                widget.title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const Spacer(),
              if (_hasChanges)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Unsaved',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: _isLoading ? null : _handleRefresh,
                tooltip: 'Refresh',
              ),
            ],
          ),
        ),

        // Content area
        Expanded(
          child: _buildContent(context),
        ),
      ],
    );
  }

  Widget _buildContent(BuildContext context) {
    // Loading state
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    // Error state
    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 48,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              _errorMessage!,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _handleRefresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    // Empty state
    if (_records.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 48,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              widget.emptyMessage,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    // List of records
    return ListView.builder(
      itemCount: _records.length,
      itemBuilder: (context, index) {
        final record = _records[index];
        final recordId = record['i']?.toString();
        final isSelected = recordId == _selectedRecordId;

        return ListTile(
          leading: CircleAvatar(
            child: Text(
              record['n']?.toString().substring(0, 1).toUpperCase() ?? '?',
            ),
          ),
          title: Text(record['n']?.toString() ?? 'Untitled'),
          subtitle: record['c'] != null
              ? Text(record['c'].toString())
              : null,
          selected: isSelected,
          selectedTileColor:
              Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3),
          onTap: recordId != null ? () => _handleRecordTap(recordId) : null,
          trailing: isSelected
              ? Icon(
                  Icons.check_circle,
                  color: Theme.of(context).colorScheme.primary,
                )
              : null,
        );
      },
    );
  }
}
