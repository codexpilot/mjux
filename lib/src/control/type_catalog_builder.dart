import '../localization/message_resolver.dart';
import '../localization/ux_binding.dart';

import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';

/// Both TypeX controls share the same loading, empty and retry behavior.
/// A new source or group starts a new future. Pending data never renders.
class TypeCatalogBuilder extends StatefulWidget {
  const TypeCatalogBuilder({
    super.key,
    required this.source,
    required this.group,
    this.label,
    this.placeholder,
    required this.builder,
    this.dimensional = false,
  });

  final ITypeSource source;
  final int group;
  final String? label;
  final Widget Function(List<TypeXEntry>) builder;
  final bool dimensional;
  final Widget Function(VoidCallback? retry)? placeholder;

  @override
  State<TypeCatalogBuilder> createState() => _TypeCatalogBuilderState();
}

class _TypeCatalogBuilderState extends State<TypeCatalogBuilder> {
  late Future<List<TypeXEntry>> _catalog = _load();

  @override
  void didUpdateWidget(TypeCatalogBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source != widget.source ||
        oldWidget.group != widget.group ||
        oldWidget.dimensional != widget.dimensional) {
      _catalog = _load();
    }
  }

  Future<List<TypeXEntry>> _load({bool refresh = false}) async {
    final group = widget.group;
    final dimensional = widget.dimensional;
    final entries = await widget.source.getTypeXCatalog(
      group: group,
      refresh: refresh,
    );
    return entries
        .where(
          (e) =>
              e.isActive &&
              e.group == group &&
              (!dimensional || TableTypeDimensions.parse(e.name) != null),
        )
        .toList();
  }

  void _retry() {
    final next = _load(refresh: true);
    setState(() {
      _catalog = next;
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<TypeXEntry>>(
    future: _catalog,
    builder: (context, snapshot) {
      final loading = snapshot.connectionState != ConnectionState.done;
      if (!loading && snapshot.hasData && snapshot.data!.isNotEmpty) {
        return widget.builder(snapshot.data!);
      }
      if (widget.placeholder case final placeholder?) {
        return placeholder(loading ? null : _retry);
      }
      final failed = !loading && snapshot.hasError;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InputDecorator(
            decoration: InputDecoration(
              labelText: widget.label,
              border: const OutlineInputBorder(),
              errorText: failed
                  ? resolveSharedMessage(
                      context,
                      'type.failed',
                      fallback: 'Failed to load types',
                    )
                  : null,
            ),
            child: loading
                ? const Center(
                    child: SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : Text(
                    failed
                        ? ''
                        : resolveSharedMessage(
                            context,
                            'type.empty',
                            fallback: 'No types available',
                          ),
                  ),
          ),
          if (!loading)
            Align(
              alignment: Alignment.centerRight,
              child: UxNativeControl(
                target: UxBindingScope.maybeOf(context)?.target
                    .append(['retry']),
                child: TextButton.icon(
                  onPressed: _retry,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: Text(resolveSharedMessage(context, 'field.retry')),
                ),
              ),
            ),
        ],
      );
    },
  );
}
