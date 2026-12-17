import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Configured groups move about the centre of their usable section.
/// Positive always means right/down, even for a right-to-left item order.
double dockGroupAlignment(double space, double offset) =>
    space <= 0 ? 0 : (2 * offset / space).clamp(-1.0, 1.0);

/// Place complete targets in physical gaps, preserving reading order. Extra
/// destinations scroll within the last gap and cannot cross into an obstacle.
List<Widget> distributeItemsAcrossSections({
  required List<Widget> buttons,
  required List<Rect> sections,
  required bool isHorizontal,
  required double extent,
  required TextDirection direction,
  double? itemOffsetDp,
}) {
  final rtl = isHorizontal && direction == TextDirection.rtl;
  final gaps = rtl ? sections.reversed.toList() : sections;
  final positioned = <Widget>[];
  var next = 0;
  for (final (index, gap) in gaps.indexed) {
    if (next == buttons.length) break;
    final length = isHorizontal ? gap.width : gap.height;
    final capacity = (length / extent).floor();
    if (capacity == 0) continue;
    final end = index == gaps.length - 1
        ? buttons.length
        : math.min(next + capacity, buttons.length);
    final items = buttons.sublist(next, end);
    next = end;
    final axis = isHorizontal ? Axis.horizontal : Axis.vertical;
    final strip = Flex(
      direction: axis,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final button in items)
          SizedBox.square(dimension: extent, child: button),
      ],
    );
    final overflow = items.length > capacity;
    final shift = itemOffsetDp == null
        ? null
        : dockGroupAlignment(length - items.length * extent, itemOffsetDp);
    positioned.add(
      Positioned.fromRect(
        rect: gap,
        child: Align(
          alignment: isHorizontal
              ? (shift == null
                    ? AlignmentDirectional.centerStart
                    : Alignment(shift, 0))
              : Alignment(0, shift ?? -1),
          child: overflow
              ? SizedBox(
                  width: isHorizontal ? capacity * extent : null,
                  height: isHorizontal ? null : capacity * extent,
                  child: SingleChildScrollView(
                    primary: false,
                    scrollDirection: axis,
                    child: strip,
                  ),
                )
              : strip,
        ),
      ),
    );
  }
  return positioned;
}
