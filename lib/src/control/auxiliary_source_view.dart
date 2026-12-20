import 'package:material_ui/material_ui.dart';

import '../localization/message_resolver.dart';
import '../localization/ux_binding.dart';

/// Presentation state supplied by a host that resolves a configured source.
enum AuxiliarySourceStatus { loading, loaded, failed }

/// Displays the current state of a host-provided auxiliary source.
///
/// The host owns data access, authorization, and stale-response handling. This
/// widget displays labels only in the loaded state.
class AuxiliarySourceView extends StatelessWidget {
  const AuxiliarySourceView({
    super.key,
    required this.title,
    required this.status,
    this.labels = const [],
    this.mayBeTruncated = false,
    this.onRetry,
  });

  final String title;
  final AuxiliarySourceStatus status;
  final List<String> labels;
  final bool mayBeTruncated;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final loadFailedMsg = resolveSharedMessage(
      context,
      'source.loadFailed',
      fallback: 'Could not load related records.',
    );
    final retryMsg = resolveSharedMessage(
      context,
      'source.retry',
      fallback: 'Retry',
    );
    final noRecordsMsg = resolveSharedMessage(
      context,
      'source.noRecords',
      fallback: 'No related records',
    );
    final truncatedMsg = resolveSharedMessage(
      context,
      'source.mayBeTruncated',
      fallback: 'Results may be incomplete.',
    );

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            identifier: UxBindingScope.maybeOf(context)?.target.encoded,
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          const SizedBox(height: 8),
          switch (status) {
            AuxiliarySourceStatus.loading => const CircularProgressIndicator(),
            AuxiliarySourceStatus.failed => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(loadFailedMsg),
                UxNativeControl(
                  target: UxBindingScope.maybeOf(context)?.target
                      .append(['retry']),
                  child: TextButton(onPressed: onRetry, child: Text(retryMsg)),
                ),
              ],
            ),
            AuxiliarySourceStatus.loaded => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (labels.isEmpty)
                  Text(noRecordsMsg)
                else
                  for (final label in labels) Text(label),
                if (mayBeTruncated) Text(truncatedMsg),
              ],
            ),
          },
        ],
      ),
    );
  }
}
