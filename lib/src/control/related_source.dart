import 'package:jcore/jux.dart' as jux;
import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';

import '../localization/message_resolver.dart';
import '../localization/ux_binding.dart';
import 'auxiliary_source_view.dart';

/// Resolves one configured inspection source for the current selection.
class RelatedSourceSection extends StatefulWidget {
  const RelatedSourceSection({
    super.key,
    required this.loadLabels,
    required this.source,
    required this.record,
    required this.channelId,
    this.panelKey,
  });

  final Future<RelatedLabels> Function({
    required jux.RelatedSourceDef source,
    required Map<String, dynamic> selectedRecord,
    required int channelId,
  })
  loadLabels;
  final jux.RelatedSourceDef source;
  final Map<String, dynamic> record;
  final int channelId;

  /// Optional panel key for text reference resolution.
  /// When provided, the source title is resolved from localization.
  final String? panelKey;

  @override
  State<RelatedSourceSection> createState() => _RelatedSourceSectionState();
}

class _RelatedSourceSectionState extends State<RelatedSourceSection> {
  int _generation = 0;
  AuxiliarySourceStatus _status = AuxiliarySourceStatus.loading;
  List<String> _labels = const [];
  bool _mayBeTruncated = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(RelatedSourceSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loadLabels != widget.loadLabels ||
        oldWidget.source != widget.source ||
        oldWidget.channelId != widget.channelId ||
        oldWidget.record['i'] != widget.record['i'] ||
        oldWidget.record['dxi'] != widget.record['dxi']) {
      _load();
    }
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _status = AuxiliarySourceStatus.loading;
      _labels = const [];
      _mayBeTruncated = false;
    });
    try {
      final result = await widget.loadLabels(
        source: widget.source,
        selectedRecord: widget.record,
        channelId: widget.channelId,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _labels = result.labels;
        _mayBeTruncated = result.mayBeTruncated;
        _status = AuxiliarySourceStatus.loaded;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() => _status = AuxiliarySourceStatus.failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Resolve title from binding when panelKey is available
    if (widget.panelKey != null) {
      final textRef = widget.source.textReference(widget.panelKey!);
      final target =
          (UxBindingScope.maybeOf(context)?.target ??
                  jux.UxTargetPath.build(['panel', widget.panelKey!]))
              .append(['source', widget.source.key]);
      final binding = UxBinding(target: target, textRef: textRef);

      return UxBindingScope(
        binding: binding,
        child: Builder(
          builder: (context) {
            final binding = UxBindingScope.maybeOf(context);
            final title = binding != null
                ? resolveName(context, binding.textRef)
                : widget.source.displayLabel;
            return AuxiliarySourceView(
              title: title,
              status: _status,
              labels: _labels,
              mayBeTruncated: _mayBeTruncated,
              onRetry: _load,
            );
          },
        ),
      );
    }

    // Fallback to displayLabel when panelKey not provided
    return AuxiliarySourceView(
      title: widget.source.displayLabel,
      status: _status,
      labels: _labels,
      mayBeTruncated: _mayBeTruncated,
      onRetry: _load,
    );
  }
}
