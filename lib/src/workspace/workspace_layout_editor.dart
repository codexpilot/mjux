/// Interactive workspace layout editor with drag-to-position controls.
///
/// Provides a live preview mode where users can drag the dock to different
/// edges and reposition the three workspace buttons. Changes are temporary
/// until confirmed with Done.
library;

import 'dart:math' as math;

import 'package:jcore/jux.dart' show WorkspaceBar;
import 'package:material_ui/material_ui.dart';

import 'dock_placement.dart';
import 'workspace_layout_defaults.dart';

/// Opens a full-screen editor for workspace layout with drag controls.
///
/// Takes the current base defaults and draft overrides. Returns the edited
/// overrides on Done, or null on Cancel. The caller merges the returned
/// changes into their own draft.
Future<Map<String, Map<String, Object?>>?> editWorkspaceLayout(
  BuildContext context, {
  required WorkspaceLayoutDefaults base,
  required Map<String, Map<String, Object?>> currentDraft,
  required WorkspaceBar bar,
}) async {
  return await Navigator.of(context).push<Map<String, Map<String, Object?>>>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (context) => WorkspaceLayoutEditor(
        base: base,
        currentDraft: currentDraft,
        bar: bar,
      ),
    ),
  );
}

/// Interactive editor for workspace layout with drag controls.
///
/// Shows a live preview of the workspace with draggable dock and buttons.
/// Users can drag controls to reposition them, and changes are stored in a
/// preview draft until confirmed with Done.
class WorkspaceLayoutEditor extends StatefulWidget {
  const WorkspaceLayoutEditor({
    super.key,
    required this.base,
    required this.currentDraft,
    required this.bar,
  });

  final WorkspaceLayoutDefaults base;
  final Map<String, Map<String, Object?>> currentDraft;
  final WorkspaceBar bar;

  @override
  State<WorkspaceLayoutEditor> createState() => _WorkspaceLayoutEditorState();
}

class _WorkspaceLayoutEditorState extends State<WorkspaceLayoutEditor> {
  // Preview draft - seeded from outer draft, edited during preview
  late Map<String, Map<String, Object?>> _previewDraft;

  // Track which control is being dragged
  _DragTarget? _dragging;
  Offset _dragAnchorOffset = Offset.zero;

  @override
  void initState() {
    super.initState();
    // Seed preview draft from the current outer draft
    _previewDraft = {
      for (final group in widget.currentDraft.entries)
        group.key: Map<String, Object?>.from(group.value),
    };
  }

  WorkspaceLayoutDefaults _resolvePreview(BuildContext context) {
    // Apply preview draft on top of base to get current preview state
    final media = MediaQuery.of(context);
    return widget.base
        .withOverrides(_previewDraft)
        .resolve(
          platform: Theme.of(context).platform,
          size: media.size,
          pixelRatio: media.devicePixelRatio,
          safeInsets: media.padding,
          displayFeatures: media.displayFeatures,
        );
  }

  void _updateDockPlacement(DockPlacement newPlacement) {
    if (_getDockPlacement() == newPlacement) return;

    setState(() {
      (_previewDraft['dock'] ??= {})['placement'] = newPlacement.name;
    });
  }

  DockPlacement _getDockPlacement() {
    final placement = _previewDraft['dock']?['placement'];
    if (placement is String) {
      try {
        return DockPlacement.values.byName(placement);
      } catch (_) {}
    }
    return widget.base.placement;
  }

  DockPlacement _previewPlacement(
    WorkspaceLayoutDefaults preview,
    Size size,
    double minWidth,
    TextDirection textDirection,
  ) {
    final requested = preview.visiblePlacement;
    if (requested == DockPlacement.hiddenDrawer) return requested;

    final resolved = requested != DockPlacement.auto
        ? requested
        : size.width < preview.breakpointCompactToMedium
        ? DockPlacement.bottomBar
        : textDirection == TextDirection.rtl
        ? DockPlacement.rightRail
        : DockPlacement.leftRail;
    return resolved.isSide && size.width <= minWidth
        ? DockPlacement.bottomBar
        : resolved;
  }

  void _updateButtonPosition(
    String controlKey,
    Offset position,
    Size windowSize,
    EdgeInsets safeInsets,
    bool useSafeArea,
    double buttonSize,
  ) {
    // Calculate control boundary
    final controlBounds = useSafeArea
        ? safeInsets.deflateRect(Offset.zero & windowSize)
        : Offset.zero & windowSize;

    // Clamp position to control bounds
    final clampedX = position.dx.clamp(
      controlBounds.left,
      controlBounds.right - buttonSize,
    );
    final clampedY = position.dy.clamp(
      controlBounds.top,
      controlBounds.bottom - buttonSize,
    );
    final clampedPosition = Offset(clampedX, clampedY);

    // Check for collisions with other buttons
    final preview = _resolvePreview(context);
    final proposedRect = Rect.fromLTWH(
      clampedPosition.dx,
      clampedPosition.dy,
      buttonSize,
      buttonSize,
    );

    // Check collision with other visible buttons
    final buttons = {
      if (controlKey != 'primaryMenu' && preview.primaryMenu.visible)
        'primaryMenu': _calculateButtonRect(
          preview.primaryMenu,
          controlBounds,
          windowSize,
          safeInsets,
          useSafeArea,
        ),
      if (controlKey != 'secondaryMenu' && preview.secondaryMenu.visible)
        'secondaryMenu': _calculateButtonRect(
          preview.secondaryMenu,
          controlBounds,
          windowSize,
          safeInsets,
          useSafeArea,
        ),
      if (controlKey != 'fab' && preview.fab.visible)
        'fab': _calculateButtonRect(
          preview.fab,
          controlBounds,
          windowSize,
          safeInsets,
          useSafeArea,
        ),
    };

    // Check for overlaps
    for (final otherRect in buttons.values) {
      if (proposedRect.overlaps(otherRect)) {
        // Collision detected - for now, just prevent the update
        // In a more sophisticated implementation, we'd find the nearest valid position
        return;
      }
    }

    // Calculate available travel (control bounds minus button size)
    final availableWidth = math.max(0.0, controlBounds.width - buttonSize);
    final availableHeight = math.max(0.0, controlBounds.height - buttonSize);

    // Calculate relative position (0-1 for each axis)
    // Offset from control boundary start divided by available travel
    final relativeX = availableWidth > 0
        ? ((clampedPosition.dx - controlBounds.left) / availableWidth).clamp(
            0.0,
            1.0,
          )
        : 0.0;
    final relativeY = availableHeight > 0
        ? ((clampedPosition.dy - controlBounds.top) / availableHeight).clamp(
            0.0,
            1.0,
          )
        : 0.0;

    setState(() {
      (_previewDraft[controlKey] ??= {})['position'] = {
        'relative': [relativeX, relativeY],
      };
    });
  }

  Rect _calculateButtonRect(
    WorkspaceButtonSettings settings,
    Rect controlBounds,
    Size windowSize,
    EdgeInsets safeInsets,
    bool useSafeArea,
  ) {
    final buttonSize = settings.sizeDp;
    final bounds = useSafeArea
        ? safeInsets.deflateRect(Offset.zero & windowSize)
        : Offset.zero & windowSize;

    final availableWidth = math.max(0.0, bounds.width - buttonSize);
    final availableHeight = math.max(0.0, bounds.height - buttonSize);

    final relative = settings.position.relative;
    final left =
        bounds.left +
        (relative != null
            ? relative.dx * availableWidth
            : settings.position.inset.dx);
    final top =
        bounds.top +
        (relative != null
            ? relative.dy * availableHeight
            : settings.position.inset.dy);

    return Rect.fromLTWH(left, top, buttonSize, buttonSize);
  }

  void _done() {
    // Return the preview draft to the caller
    Navigator.of(context).pop(_previewDraft);
  }

  void _cancel() {
    // Discard preview changes
    Navigator.of(context).pop(null);
  }

  @override
  Widget build(BuildContext context) {
    final preview = _resolvePreview(context);
    final media = MediaQuery.of(context);
    final theme = Theme.of(context);
    final minWidth = widget.bar.minWidthForSideDock;
    final canvasOrigin = Offset(0, media.padding.top + kToolbarHeight);
    final previewPlacement = _previewPlacement(
      preview,
      media.size,
      minWidth,
      Directionality.of(context),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _cancel();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Edit layout'),
          automaticallyImplyLeading: false,
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: _cancel,
            tooltip: 'Cancel',
          ),
          actions: [
            TextButton(onPressed: _cancel, child: const Text('Cancel')),
            TextButton(onPressed: _done, child: const Text('Done')),
            const SizedBox(width: 8),
          ],
        ),
        body: Stack(
          children: [
            // Workspace preview background
            _WorkspacePreview(
              placement: previewPlacement,
              dockThickness: preview.barHeights.dockThickness ?? 50,
            ),

            // Keep the editing controls below draggable workspace controls.
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Dock edge', style: theme.textTheme.titleSmall),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final edge in [
                            DockPlacement.leftRail,
                            DockPlacement.rightRail,
                            DockPlacement.bottomBar,
                          ])
                            ChoiceChip(
                              label: Text(_edgeName(edge)),
                              selected: _getDockPlacement() == edge,
                              onSelected:
                                  media.size.width <= minWidth && edge.isSide
                                  ? null
                                  : (_) => _updateDockPlacement(edge),
                            ),
                        ],
                      ),
                      if (media.size.width <= minWidth &&
                          _getDockPlacement().isSide) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Side rails require width > ${minWidth.toInt()} dp',
                          style: TextStyle(
                            color: theme.colorScheme.error,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const Divider(height: 24),
                      Text(
                        'Drag the dock or buttons to reposition them',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Draggable dock overlay
            if (previewPlacement != DockPlacement.hiddenDrawer)
              _DraggableDockOverlay(
                placement: previewPlacement,
                thickness: preview.barHeights.dockThickness ?? 50,
                windowSize: media.size,
                canvasOrigin: canvasOrigin,
                minWidthForSideDock: minWidth,
                isDragging: _dragging == _DragTarget.dock,
                onDragUpdate: (position) {
                  // Determine closest eligible edge based on drag position
                  final distances = <DockPlacement, double>{
                    DockPlacement.leftRail: position.dx,
                    DockPlacement.rightRail: media.size.width - position.dx,
                    DockPlacement.bottomBar: media.size.height - position.dy,
                  };

                  DockPlacement? closestEdge;
                  var closestDistance = double.infinity;

                  for (final entry in distances.entries) {
                    // Check if edge is eligible (side rails need width > minWidth)
                    final eligible =
                        !entry.key.isSide || media.size.width > minWidth;
                    if (eligible && entry.value < closestDistance) {
                      closestDistance = entry.value;
                      closestEdge = entry.key;
                    }
                  }

                  if (closestEdge != null) {
                    _updateDockPlacement(closestEdge);
                  }
                },
                onDragStart: () => setState(() => _dragging = _DragTarget.dock),
                onDragEnd: () => setState(() => _dragging = null),
              ),

            // Draggable button overlays
            _DraggableButtonOverlay(
              controlKey: 'primaryMenu',
              target: _DragTarget.primaryMenu,
              settings: preview.primaryMenu,
              windowSize: media.size,
              safeInsets: media.padding,
              canvasOrigin: canvasOrigin,
              useSafeArea: preview.useSafeArea,
              isDragging: _dragging == _DragTarget.primaryMenu,
              icon: Icons.menu,
              onDragUpdate: (position) => _updateButtonPosition(
                'primaryMenu',
                position - _dragAnchorOffset,
                media.size,
                media.padding,
                preview.useSafeArea,
                preview.primaryMenu.sizeDp,
              ),
              onDragStart: (anchor) => setState(() {
                _dragging = _DragTarget.primaryMenu;
                _dragAnchorOffset = anchor;
              }),
              onDragEnd: () => setState(() {
                _dragging = null;
                _dragAnchorOffset = Offset.zero;
              }),
            ),

            _DraggableButtonOverlay(
              controlKey: 'secondaryMenu',
              target: _DragTarget.secondaryMenu,
              settings: preview.secondaryMenu,
              windowSize: media.size,
              safeInsets: media.padding,
              canvasOrigin: canvasOrigin,
              useSafeArea: preview.useSafeArea,
              isDragging: _dragging == _DragTarget.secondaryMenu,
              icon: Icons.account_circle,
              onDragUpdate: (position) => _updateButtonPosition(
                'secondaryMenu',
                position - _dragAnchorOffset,
                media.size,
                media.padding,
                preview.useSafeArea,
                preview.secondaryMenu.sizeDp,
              ),
              onDragStart: (anchor) => setState(() {
                _dragging = _DragTarget.secondaryMenu;
                _dragAnchorOffset = anchor;
              }),
              onDragEnd: () => setState(() {
                _dragging = null;
                _dragAnchorOffset = Offset.zero;
              }),
            ),

            if (preview.fab.visible)
              _DraggableButtonOverlay(
                controlKey: 'fab',
                target: _DragTarget.fab,
                settings: preview.fab,
                windowSize: media.size,
                safeInsets: media.padding,
                canvasOrigin: canvasOrigin,
                useSafeArea: preview.useSafeArea,
                isDragging: _dragging == _DragTarget.fab,
                icon: Icons.add,
                onDragUpdate: (position) => _updateButtonPosition(
                  'fab',
                  position - _dragAnchorOffset,
                  media.size,
                  media.padding,
                  preview.useSafeArea,
                  preview.fab.sizeDp,
                ),
                onDragStart: (anchor) => setState(() {
                  _dragging = _DragTarget.fab;
                  _dragAnchorOffset = anchor;
                }),
                onDragEnd: () => setState(() {
                  _dragging = null;
                  _dragAnchorOffset = Offset.zero;
                }),
              ),
          ],
        ),
      ),
    );
  }

  String _edgeName(DockPlacement placement) => switch (placement) {
    DockPlacement.leftRail => 'Left',
    DockPlacement.rightRail => 'Right',
    DockPlacement.bottomBar => 'Bottom',
    _ => 'Auto',
  };
}

enum _DragTarget { dock, primaryMenu, secondaryMenu, fab }

/// Simplified workspace preview showing dock and surface areas.
class _WorkspacePreview extends StatelessWidget {
  const _WorkspacePreview({
    required this.placement,
    required this.dockThickness,
  });

  final DockPlacement placement;
  final double dockThickness;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      child: CustomPaint(
        painter: _WorkspacePreviewPainter(
          placement: placement,
          dockThickness: dockThickness,
          theme: Theme.of(context),
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _WorkspacePreviewPainter extends CustomPainter {
  _WorkspacePreviewPainter({
    required this.placement,
    required this.dockThickness,
    required this.theme,
  });

  final DockPlacement placement;
  final double dockThickness;
  final ThemeData theme;

  @override
  void paint(Canvas canvas, Size size) {
    final dockPaint = Paint()
      ..color = theme.colorScheme.primaryContainer
      ..style = PaintingStyle.fill;

    final surfacePaint = Paint()
      ..color = theme.colorScheme.surface
      ..style = PaintingStyle.fill;

    // Draw dock background based on placement
    if (placement == DockPlacement.leftRail) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, dockThickness, size.height),
        dockPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(
          dockThickness,
          0,
          size.width - dockThickness,
          size.height,
        ),
        surfacePaint,
      );
    } else if (placement == DockPlacement.rightRail) {
      canvas.drawRect(
        Rect.fromLTWH(
          size.width - dockThickness,
          0,
          dockThickness,
          size.height,
        ),
        dockPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width - dockThickness, size.height),
        surfacePaint,
      );
    } else if (placement == DockPlacement.bottomBar) {
      canvas.drawRect(
        Rect.fromLTWH(
          0,
          size.height - dockThickness,
          size.width,
          dockThickness,
        ),
        dockPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, size.height - dockThickness),
        surfacePaint,
      );
    } else {
      // Hidden drawer - no dock visible
      canvas.drawRect(Offset.zero & size, surfacePaint);
    }
  }

  @override
  bool shouldRepaint(_WorkspacePreviewPainter oldDelegate) =>
      placement != oldDelegate.placement ||
      dockThickness != oldDelegate.dockThickness;
}

/// Draggable overlay for the dock.
class _DraggableDockOverlay extends StatelessWidget {
  const _DraggableDockOverlay({
    required this.placement,
    required this.thickness,
    required this.windowSize,
    required this.canvasOrigin,
    required this.minWidthForSideDock,
    required this.isDragging,
    required this.onDragUpdate,
    required this.onDragStart,
    required this.onDragEnd,
  });

  final DockPlacement placement;
  final double thickness;
  final Size windowSize;
  final Offset canvasOrigin;
  final double minWidthForSideDock;
  final bool isDragging;
  final ValueChanged<Offset> onDragUpdate;
  final VoidCallback onDragStart;
  final VoidCallback onDragEnd;

  @override
  Widget build(BuildContext context) {
    final Rect dockBounds;
    if (placement == DockPlacement.leftRail) {
      dockBounds = Rect.fromLTWH(0, 0, thickness, windowSize.height);
    } else if (placement == DockPlacement.rightRail) {
      dockBounds = Rect.fromLTWH(
        windowSize.width - thickness,
        0,
        thickness,
        windowSize.height,
      );
    } else if (placement == DockPlacement.bottomBar) {
      dockBounds = Rect.fromLTWH(
        0,
        windowSize.height - thickness,
        windowSize.width,
        thickness,
      );
    } else {
      return const SizedBox.shrink();
    }

    return Positioned(
      left: dockBounds.left,
      top: dockBounds.top - canvasOrigin.dy,
      width: dockBounds.width,
      height: dockBounds.height,
      child: GestureDetector(
        onPanStart: (_) => onDragStart(),
        onPanUpdate: (details) => onDragUpdate(details.globalPosition),
        onPanEnd: (_) => onDragEnd(),
        child: Container(
          decoration: BoxDecoration(
            color: isDragging
                ? Colors.blue.withValues(alpha: 0.6)
                : Colors.blue.withValues(alpha: 0.3),
            border: Border.all(color: Colors.blue, width: isDragging ? 3 : 2),
          ),
          child: Center(
            child: Icon(Icons.drag_indicator, color: Colors.white, size: 32),
          ),
        ),
      ),
    );
  }
}

/// Draggable overlay for a button (menu or FAB).
class _DraggableButtonOverlay extends StatelessWidget {
  const _DraggableButtonOverlay({
    required this.controlKey,
    required this.target,
    required this.settings,
    required this.windowSize,
    required this.safeInsets,
    required this.canvasOrigin,
    required this.useSafeArea,
    required this.isDragging,
    required this.icon,
    required this.onDragUpdate,
    required this.onDragStart,
    required this.onDragEnd,
  });

  final String controlKey;
  final _DragTarget target;
  final WorkspaceButtonSettings settings;
  final Size windowSize;
  final EdgeInsets safeInsets;
  final Offset canvasOrigin;
  final bool useSafeArea;
  final bool isDragging;
  final IconData icon;
  final ValueChanged<Offset> onDragUpdate;
  final ValueChanged<Offset> onDragStart;
  final VoidCallback onDragEnd;

  @override
  Widget build(BuildContext context) {
    if (!settings.visible) return const SizedBox.shrink();

    // Resolve the anchor or relative position inside the selected boundary.
    final controlBounds = useSafeArea
        ? safeInsets.deflateRect(Offset.zero & windowSize)
        : Offset.zero & windowSize;

    final buttonSize = settings.sizeDp;
    final buttonRect = settings.position.target(controlBounds, buttonSize);
    final visibleTop = math.max(buttonRect.top, canvasOrigin.dy);

    return Positioned(
      left: buttonRect.left - canvasOrigin.dx,
      top: visibleTop - canvasOrigin.dy,
      width: buttonSize,
      height: buttonSize,
      child: GestureDetector(
        onPanStart: (details) => onDragStart(details.localPosition),
        onPanUpdate: (details) => onDragUpdate(details.globalPosition),
        onPanEnd: (_) => onDragEnd(),
        child: Container(
          decoration: BoxDecoration(
            color: isDragging
                ? Colors.orange.withValues(alpha: 0.8)
                : Colors.orange.withValues(alpha: 0.5),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.orange, width: isDragging ? 3 : 2),
          ),
          child: Icon(icon, color: Colors.white, size: buttonSize * 0.5),
        ),
      ),
    );
  }
}
