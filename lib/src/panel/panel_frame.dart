import 'dart:math' as math;

import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:jcore/jux.dart';
import 'package:material_ui/material_ui.dart';

import '../layout/bar_layout.dart';
import 'action_bar.dart';

typedef PanelBarSizes = ({double title, double font, double toolbar});

/// The title, action strip and scrollable body have the same lifetime.
/// Only the strip changes parents when the panel crosses its inline boundary.
class PanelFrame extends StatefulWidget {
  const PanelFrame({
    super.key,
    required this.bars,
    required this.title,
    required this.toolbar,
    required this.body,
    this.titleColor,
    this.toolbarEndInset = 0,
    this.config = const PanelActionBarConfig(),
    this.actionCount = 0,
    this.titleSize,
    this.leading,
    this.trailing,
    this.titlePadding = EdgeInsets.zero,
    this.corners = EdgeInsets.zero,
    this.scrollIdentity,
  });

  final PanelBarSizes bars;
  final Widget title, body;
  final Widget? toolbar, leading, trailing;
  final Color? titleColor;
  final double toolbarEndInset;
  final PanelActionBarConfig config;
  final int actionCount;

  /// Complete heading including menu and badge, excluding padding and buttons.
  final Size? titleSize;
  final EdgeInsetsGeometry titlePadding;
  final EdgeInsets corners;
  final Object? scrollIdentity;

  static Size measure(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: MediaQuery.boldTextOf(context)
            ? style.merge(const TextStyle(fontWeight: FontWeight.bold))
            : style,
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 1,
    )..layout();
    final size = Size(painter.width.ceilToDouble(), painter.height);
    painter.dispose();
    return size;
  }

  @override
  State<PanelFrame> createState() => _PanelFrameState();
}

class _PanelFrameState extends State<PanelFrame> {
  final _strip = GlobalKey();
  bool _hidden = false;
  double _editorWidth = 0;

  @override
  void didUpdateWidget(PanelFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.toolbar?.key != oldWidget.toolbar?.key ||
        widget.toolbar.runtimeType != oldWidget.toolbar.runtimeType) {
      _editorWidth = 0;
    }
    if (widget.config.placement != oldWidget.config.placement ||
        widget.scrollIdentity != oldWidget.scrollIdentity) {
      _hidden = false;
    }
  }

  bool get _autoHide => widget.config.placement == ActionBarPlacement.autoHide;

  bool _scroll(ScrollNotification event) {
    if (!_autoHide || _editorWidth > 0 || event.metrics.axis != Axis.vertical) {
      return false;
    }
    final metrics = event.metrics;
    if (event is UserScrollNotification &&
        event.direction != ScrollDirection.idle) {
      // Don't hide if releasing the row would leave no way to scroll back.
      final hide =
          event.direction == ScrollDirection.reverse &&
          (_hidden ||
              metrics.maxScrollExtent - metrics.minScrollExtent >
                  _toolbarHeight);
      if (hide != _hidden) setState(() => _hidden = hide);
    } else if (_hidden &&
        event is ScrollUpdateNotification &&
        metrics.pixels <= metrics.minScrollExtent) {
      setState(() => _hidden = false);
    }
    return false;
  }

  bool _metrics(ScrollMetricsNotification event) {
    if (_hidden &&
        event.metrics.axis == Axis.vertical &&
        event.metrics.extentBefore == 0 &&
        event.metrics.extentAfter == 0) {
      setState(() => _hidden = false);
    }
    return false;
  }

  double get _toolbarHeight =>
      widget.bars.toolbar +
      (widget.config.showLabels ? ActionStrip.labelHeight(context) : 0);

  bool _inline(double width) {
    final heading = widget.titleSize;
    if (!width.isFinite ||
        widget.config.placement != ActionBarPlacement.inline ||
        widget.toolbar == null ||
        heading == null ||
        widget.bars.title < math.max(48, heading.height)) {
      return false;
    }
    final span =
        WorkspaceBars.maybeOf(context)?.bar.span.toNum().toDouble() ??
        IBar.defaultSpan;
    final usable =
        width - widget.corners.horizontal - (widget.leading == null ? 0 : 48);
    final required =
        widget.titlePadding.horizontal +
        heading.width +
        (widget.trailing == null ? 0 : 48) +
        math.max(_editorWidth, ActionStrip.minimumWidth(widget.actionCount));
    return usable >= 3 * span && usable >= required;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final inline = _inline(box.maxWidth);
      final colors = Theme.of(context).colorScheme;
      Widget row(String name, double height, Widget child, [Color? color]) =>
          Container(
            key: ValueKey(name),
            height: height,
            color: color ?? colors.surface,
            foregroundDecoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: colors.outlineVariant)),
            ),
            child: child,
          );
      final actions = KeyedSubtree(
        key: _strip,
        child: ActionStripScope(
          inline: inline,
          setEditorWidth: (width) => setState(() {
            _editorWidth = width;
            _hidden = false;
          }),
          config: widget.config,
          child: widget.toolbar ?? const SizedBox.shrink(),
        ),
      );
      final heading = Padding(
        padding:
            widget.corners +
            widget.titlePadding.resolve(Directionality.of(context)),
        child: Row(
          children: [
            if (widget.leading case final back?)
              SizedBox.square(dimension: 48, child: back),
            if (inline) ...[
              SizedBox(width: widget.titleSize!.width, child: widget.title),
              Expanded(child: SizedBox(height: 48, child: actions)),
            ] else
              Expanded(child: widget.title),
            if (widget.trailing case final end?)
              SizedBox.square(dimension: 48, child: end),
          ],
        ),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row('title-bar', widget.bars.title, heading, widget.titleColor),
          if (!inline && widget.toolbar != null)
            Visibility(
              visible: !_hidden,
              maintainState: true,
              child: Padding(
                padding: EdgeInsets.only(right: widget.toolbarEndInset),
                child: row('toolbar', _toolbarHeight, actions),
              ),
            ),
          Expanded(
            key: const ValueKey('panel-body'),
            child: NotificationListener<ScrollMetricsNotification>(
              onNotification: _metrics,
              child: NotificationListener<ScrollNotification>(
                onNotification: _scroll,
                child: widget.body,
              ),
            ),
          ),
        ],
      );
    },
  );
}
