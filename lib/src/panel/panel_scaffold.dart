/// Panel scaffold that integrates with native workspace shell.
///
/// Provides AppBar configuration that reserves corner space for
/// universal buttons based on dock placement.
library;

import 'package:jcore/jux.dart' show PanelActionBarConfig;
import 'package:material_ui/material_ui.dart';

import '../layout/bar_layout.dart';
import '../workspace/dock_geometry.dart';
import '../workspace/dock_placement.dart';
import 'action_bar.dart';
import 'panel_frame.dart';

/// Scaffold for panels that integrates with native workspace shell.
///
/// Provides an AppBar that:
/// - Auto-sizes to content (typically ~50dp with default typography)
/// - Reserves corner space for floating buttons
/// - Supports panel-specific title and actions
///
/// Usage:
/// ```dart
/// PanelScaffold(
///   dockPlacement: DockPlacement.bottomBar,
///   title: 'ModelX Collection',
///   actions: [
///     IconButton(icon: Icon(Icons.refresh), onPressed: onRefresh),
///     IconButton(icon: Icon(Icons.add), onPressed: onCreate),
///   ],
///   body: collectionListView,
/// )
/// ```
class PanelScaffold extends StatelessWidget {
  const PanelScaffold({
    super.key,
    required this.title,
    required this.body,
    this.dockPlacement = DockPlacement.bottomBar,
    this.actions = const [],
    this.actionBar,
    this.leading,
    this.bottom,
    this.floatingActionButton,
    this.backgroundColor,
  });

  /// Panel title displayed in AppBar.
  final String title;

  /// Panel content.
  final Widget body;

  /// Current dock placement (determines corner reservations).
  final DockPlacement dockPlacement;

  /// Icon actions in display order. Supply tooltips for labels and accessibility.
  final List<Widget> actions;

  /// Use the shared panel placement rules. Omit to keep the original AppBar.
  final PanelActionBarConfig? actionBar;

  /// Leading widget (typically Back button for panel history).
  ///
  /// Note: This is different from the universal Navigation button.
  /// It's for panel-level back navigation (e.g., Inspection → Collection).
  final Widget? leading;

  /// Optional widget to display below the AppBar (e.g., tabs).
  final PreferredSizeWidget? bottom;

  /// Optional FAB for panel-specific actions (z-index 500).
  final Widget? floatingActionButton;

  /// Background color for the scaffold.
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final geometry = WorkspaceBars.maybeOf(context)?.geometry;
    if (actionBar case final config?) {
      return _adaptive(context, geometry, config);
    }
    if (geometry != null) {
      // The outer workspace already reserved the safe insets and keyboard.
      return Padding(
        padding: geometry.panelInsets,
        child: Scaffold(
          primary: false,
          resizeToAvoidBottomInset: false,
          backgroundColor: backgroundColor,
          appBar: AppBar(
            primary: false,
            automaticallyImplyLeading: false,
            automaticallyImplyActions: false,
            titleSpacing: 0,
            title: _measuredTitle(context, geometry),
            bottom: bottom,
          ),
          body: body,
          floatingActionButton: floatingActionButton,
        ),
      );
    }
    final insets = DockGeometry.headerInsets(dockPlacement);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,

        // Reserve leading space for Navigation button (if not covered by rail)
        leadingWidth: leading != null
            ? null // Let Flutter calculate width for explicit leading widget
            : insets.left,
        leading: leading ?? const SizedBox.shrink(),

        // No spacing between leading and title
        titleSpacing: 0,
        title: Text(title, overflow: TextOverflow.ellipsis),

        // Actions with trailing space for Account button (if not covered by rail)
        actions: [
          ...actions,
          SizedBox(width: insets.right),
        ],

        bottom: bottom,
      ),
      body: body,
      floatingActionButton: floatingActionButton,
    );
  }

  Widget _adaptive(
    BuildContext context,
    DockGeometry? geometry,
    PanelActionBarConfig config,
  ) {
    final font = geometry?.titleFontSize ?? 16.0;
    final style = Theme.of(context).textTheme.titleMedium!
        .copyWith(fontSize: font);
    final frame = PanelFrame(
      bars: (
        title: geometry?.titleBarHeight ?? kPanelBarHeight,
        font: font,
        toolbar: geometry?.toolbarHeight ?? kPanelBarHeight,
      ),
      config: config,
      title: Text(
        title,
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      titleSize: PanelFrame.measure(context, title, style),
      titlePadding: const EdgeInsets.symmetric(horizontal: 14),
      corners:
          geometry?.cornerReservations ??
          DockGeometry.headerInsets(dockPlacement),
      leading: leading,
      actionCount: actions.length,
      toolbar: actions.isEmpty
          ? null
          : ActionStrip(
              panel: title,
              showLabels: config.showLabels,
              controls: [
                for (final action in actions)
                  (
                    button: action,
                    label: switch (action) {
                      IconButton(:final tooltip) ||
                      PopupMenuButton(:final tooltip) => tooltip ?? '',
                      Tooltip(:final message) => message ?? '',
                      _ => '',
                    },
                  ),
              ],
            ),
      body: bottom == null
          ? body
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: bottom!.preferredSize.height, child: bottom),
                Expanded(child: body),
              ],
            ),
    );
    return Padding(
      padding: geometry?.panelInsets ?? EdgeInsets.zero,
      child: Scaffold(
        primary: geometry == null,
        resizeToAvoidBottomInset: geometry == null,
        backgroundColor: backgroundColor,
        floatingActionButton: floatingActionButton,
        body: geometry == null ? SafeArea(child: frame) : frame,
      ),
    );
  }

  Widget _measuredTitle(BuildContext context, DockGeometry geometry) {
    // Simple Row layout with corner offsets
    return Padding(
      padding: geometry.cornerReservations,
      child: Row(
        children: [
          ?leading,
          if (leading != null) const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: TextStyle(fontSize: geometry.titleFontSize),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}
