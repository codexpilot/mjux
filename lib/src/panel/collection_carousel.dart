part of 'collection_view_body.dart';

/// Horizontal scrolling and selection reveal belong to a single placement.
/// The host scopes page storage by its live instance and data parent.
class _CollectionCarouselX extends StatefulWidget {
  const _CollectionCarouselX({
    required super.key,
    required this.rows,
    required this.selectedId,
    required this.itemBuilder,
  });

  final List<Map<String, dynamic>> rows;
  final Object? selectedId;
  final IndexedWidgetBuilder itemBuilder;

  @override
  State<_CollectionCarouselX> createState() => _CollectionCarouselStateX();
}

class _CollectionCarouselStateX extends State<_CollectionCarouselX> {
  static const _extent = 156.0;
  final _scroll = ScrollController();
  bool _previous = false, _next = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_edges);
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealChange());
  }

  @override
  void didUpdateWidget(_CollectionCarouselX oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedId != widget.selectedId) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealChange());
    }
  }

  // Restore the exact offset across layouts unless the user picked a
  // different row in L1. Then scroll just enough to show the new selection.
  void _revealChange() {
    if (!mounted || !_scroll.hasClients) return;
    final storage = PageStorage.maybeOf(context);
    final id = widget.selectedId;
    if (storage?.readState(context) == id) return;
    storage?.writeState(context, id);
    final index = widget.rows.indexWhere((row) => row['i'] == id);
    if (index < 0) return;
    final p = _scroll.position;
    final start = index * _extent;
    final target = p.pixels.clamp(
      (start + _extent - p.viewportDimension).clamp(0.0, start),
      start,
    );
    if (target != p.pixels) _scroll.jumpTo(target);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _edges() {
    if (!mounted || !_scroll.hasClients) return;
    final p = _scroll.position;
    final previous = p.extentBefore > .5;
    final next = p.extentAfter > .5;
    if (previous != _previous || next != _next) {
      setState(() {
        _previous = previous;
        _next = next;
      });
    }
  }

  void _page(int direction) {
    final p = _scroll.position;
    _scroll.animateTo(
      (p.pixels + direction * p.viewportDimension).clamp(
        0.0,
        p.maxScrollExtent,
      ),
      duration: const Duration(milliseconds: 230),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final behavior = ScrollConfiguration.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final arrows = box.maxWidth >= 208;
        return Center(
          child: SizedBox(
            height: 80,
            child: Row(
              children: [
                if (arrows)
                  IconButton(
                    key: const ValueKey('carousel-previous'),
                    tooltip: resolveSharedMessage(
                      context,
                      'collection.previousItems',
                      fallback: 'Previous items',
                    ),
                    onPressed: _previous ? () => _page(-1) : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                Expanded(
                  child: NotificationListener<ScrollMetricsNotification>(
                    onNotification: (_) {
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => _edges(),
                      );
                      return false;
                    },
                    child: ScrollConfiguration(
                      behavior: behavior.copyWith(
                        dragDevices: {
                          ...behavior.dragDevices,
                          PointerDeviceKind.mouse,
                        },
                      ),
                      child: ListView.builder(
                        key: const PageStorageKey('carousel'),
                        controller: _scroll,
                        scrollDirection: Axis.horizontal,
                        itemCount: widget.rows.length,
                        itemExtent: _extent,
                        itemBuilder: widget.itemBuilder,
                      ),
                    ),
                  ),
                ),
                if (arrows)
                  IconButton(
                    key: const ValueKey('carousel-next'),
                    tooltip: resolveSharedMessage(
                      context,
                      'collection.nextItems',
                      fallback: 'Next items',
                    ),
                    onPressed: _next ? () => _page(1) : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
