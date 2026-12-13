import 'package:material_ui/material_ui.dart';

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
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          switch (status) {
            AuxiliarySourceStatus.loading => const CircularProgressIndicator(),
            AuxiliarySourceStatus.failed => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Could not load related records.'),
                TextButton(onPressed: onRetry, child: const Text('Retry')),
              ],
            ),
            AuxiliarySourceStatus.loaded => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (labels.isEmpty)
                  const Text('No related records')
                else
                  for (final label in labels) Text(label),
                if (mayBeTruncated) const Text('Results may be incomplete.'),
              ],
            ),
          },
        ],
      ),
    );
  }
}
