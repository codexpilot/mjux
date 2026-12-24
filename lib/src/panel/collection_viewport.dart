import 'package:flutter/widgets.dart';

// A taller fallback viewport may temporarily clamp a table's scroll offset.
// Keep the last user position until a new scroll supersedes it.
class CollectionViewport extends StatefulWidget {
  const CollectionViewport({super.key, required this.child});
  final Widget child;

  @override
  State<CollectionViewport> createState() => _CollectionViewportState();
}

class _CollectionViewportState extends State<CollectionViewport> {
  final _offsets = <Axis, double>{};
  bool _restoring = false;

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollUpdateNotification>(
        onNotification: (event) {
          if (!_restoring && !event.metrics.outOfRange) {
            _offsets[event.metrics.axis] = event.metrics.pixels;
          }
          return false;
        },
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: (event) {
            final target = _offsets[event.metrics.axis];
            if (target == null) return false;
            final position = Scrollable.maybeOf(
              event.context,
              axis: event.metrics.axis,
            )?.position;
            if (position == null || position.isScrollingNotifier.value) {
              return false;
            }
            final offset = target.clamp(
              position.minScrollExtent,
              position.maxScrollExtent,
            );
            if (position.pixels != offset) {
              _restoring = true;
              try {
                position.jumpTo(offset);
              } finally {
                _restoring = false;
              }
            }
            return false;
          },
          child: widget.child,
        ),
      );
}
