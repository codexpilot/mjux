/// Shared Flutter widgets for JCore-managed record workspaces.
library;

export 'package:jcore/jux.dart' show ActionBarPlacement, PanelActionBarConfig;

export 'src/app/jux_app.dart';
export 'src/layout/bar_layout.dart';
export 'src/layout/surface_panel_layout.dart';
export 'src/layout/stacked_panels.dart' show StackedPanels;
export 'src/workspace/adaptive_workspace_renderer.dart';
export 'src/workspace/dock_geometry.dart';
export 'src/workspace/dock_placement.dart';
export 'src/workspace/dock_settings_dialog.dart';
export 'src/workspace/native_workspace_shell.dart';
export 'src/workspace/navigation_destinations.dart';
export 'src/workspace/surface_layout_defaults.dart';
export 'src/workspace/workspace.dart' show Workspace;
export 'src/workspace/universal_button.dart';
export 'src/workspace/workspace_host.dart';
export 'src/workspace/workspace_layout_defaults.dart';
export 'src/workspace/workspace_layout_preferences.dart';
export 'src/workspace/panel_workspace_view.dart';
export 'src/workspace/workspace_size_class.dart';
export 'src/panel/form_body.dart';
export 'src/panel/collection_view_body.dart';
export 'src/panel/panel_scaffold.dart';

export 'src/panel/action_bar.dart' hide ActionStripScope, collectionViewControl;
export 'src/panel/record_data_panel.dart';
export 'src/panel/collection_viewport.dart';
export 'src/panel/panel_command_bar.dart';
export 'src/panel/panel_top_bar.dart';
export 'src/control/auxiliary_source_view.dart';
export 'src/control/change_password.dart';
export 'src/control/dimensional_selector.dart';
export 'src/control/domain_selector.dart';
export 'src/control/related_source.dart';
export 'src/control/typex_selector.dart';
export 'src/renderer/renderer.dart';
export 'src/renderer/renderer_registry.dart';
export 'src/localization/jux_localization_scope.dart';
export 'src/localization/ux_binding.dart';
export 'src/localization/message_resolver.dart';
export 'src/renderer/panel_renderer.dart';
