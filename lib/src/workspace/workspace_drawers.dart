import 'package:jcore/jux.dart' show UxTargetPath;
import 'package:material_ui/material_ui.dart';

import '../localization/message_resolver.dart';
import 'dock_geometry.dart';

/// Both hosts use physical left and right controls. Flutter's drawer and
/// endDrawer are directional, so the bindings swap in an RTL window.
class WorkspaceDrawers {
  final _key = GlobalKey<ScaffoldState>();

  bool get _rtl => Directionality.of(_key.currentContext!) == TextDirection.rtl;

  void openNavigation() {
    final state = _key.currentState;
    if (state == null) return;
    _rtl ? state.openEndDrawer() : state.openDrawer();
  }

  void closeNavigation() {
    final state = _key.currentState;
    if (state == null) return;
    _rtl ? state.closeEndDrawer() : state.closeDrawer();
  }

  void _openAccount() {
    final state = _key.currentState;
    if (state == null) return;
    _rtl ? state.openDrawer() : state.openEndDrawer();
  }

  Widget accountButton(BuildContext context, UxTargetPath path) =>
      UxNativeControl(
        target: path.append(['account']),
        child: IconButton(
          tooltip: resolveSharedMessage(
            context,
            'workspace.account',
            fallback: resolveSharedMessage(
              context,
              'drawer.account',
              fallback: 'Account',
            ),
          ),
          style: IconButton.styleFrom(
            minimumSize: Size.square(
              minimumWorkspaceTarget(Theme.of(context).platform),
            ),
            visualDensity: VisualDensity.standard,
          ),
          icon: const Icon(Icons.account_circle),
          onPressed: _openAccount,
        ),
      );

  Widget scaffold(
    BuildContext context, {
    required UxTargetPath path,
    required String workspace,
    required List<Widget> destinations,
    required VoidCallback onSettings,
    VoidCallback? onOpenRoute,
    VoidCallback? Function()? backAction,
    required VoidCallback onPassword,
    required VoidCallback onSignOut,
    required Widget body,
    VoidCallback? onChangeDomain,
    List<Widget> windowActions = const [],
    String? applicationTitle,
    Widget? applicationActions,
    bool showAccount = true,
    WidgetBuilder? notificationsBuilder,
    bool fullSettings = false,
    bool? resizeToAvoidBottomInset,
  }) {
    String label(String key, String fallback) =>
        resolveSharedMessage(context, key, fallback: fallback);

    Widget heading(String key, String title) => Semantics(
      header: true,
      child: Padding(
        key: ValueKey('drawer-$key'),
        padding: const EdgeInsetsDirectional.fromSTEB(16, 20, 16, 8),
        child: Text(
          label('drawer.$key', title),
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(color: Theme.of(context).colorScheme.primary),
        ),
      ),
    );

    Widget command(
      String id,
      IconData icon,
      String title,
      VoidCallback action,
    ) => UxNativeControl(
      target: path.append(['menu', id]),
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        onTap: () {
          final state = _key.currentState;
          if (state == null) return;
          if (state.isDrawerOpen) state.closeDrawer();
          if (state.isEndDrawerOpen) state.closeEndDrawer();
          action();
        },
      ),
    );

    Widget drawer(String id, List<Widget> children) => Drawer(
      key: ValueKey(id),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: children,
        ),
      ),
    );

    final left = drawer('workspace-drawer', [
      heading('workspace', 'Workspace'),
      if (workspace.isNotEmpty &&
          workspace != label('drawer.workspace', 'Workspace'))
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(workspace, style: Theme.of(context).textTheme.titleLarge),
        ),
      if (backAction != null)
        Builder(
          builder: (context) {
            final action = backAction();
            if (action == null) return const SizedBox.shrink();
            return command(
              'back',
              Icons.arrow_back,
              label('workspace.back', 'Back'),
              action,
            );
          },
        ),
      if (onOpenRoute != null)
        command(
          'route',
          Icons.link,
          label('workspace.openRoute', 'Open route'),
          onOpenRoute,
        ),
      command(
        'settings',
        Icons.settings_outlined,
        fullSettings
            ? label('workspace.settings', 'Workspace settings')
            : label('workspace.dockSettings', 'Dock settings'),
        onSettings,
      ),
      const Divider(),
      heading('navigation', 'Navigation'),
      ...destinations,
    ]);
    final right = !showAccount
        ? null
        : drawer('account-drawer', [
            heading('account', 'Account'),
            command(
              'password',
              Icons.password,
              label('password.change', 'Change password'),
              onPassword,
            ),
            command(
              'signOut',
              Icons.logout,
              label('workspace.signOut', 'Sign out'),
              onSignOut,
            ),
            const Divider(),
            heading('application', 'Application'),
            if (applicationTitle != null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: Text(applicationTitle),
              ),
            ?applicationActions,
            if (onChangeDomain != null)
              command(
                'domain',
                Icons.domain,
                label('workspace.domain', 'Change domain'),
                onChangeDomain,
              )
            else if (applicationTitle == null && applicationActions == null)
              ListTile(
                title: Text(
                  label('workspace.noActions', 'No available actions'),
                ),
              ),
            const Divider(),
            ...windowActions,
            heading('notifications', 'Notifications'),
            if (notificationsBuilder != null)
              Builder(builder: notificationsBuilder)
            else
              ListTile(
                leading: const Icon(Icons.notifications_none),
                title: Text(
                  label('workspace.noNotifications', 'No notifications'),
                ),
              ),
          ]);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Scaffold(
      key: _key,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      drawer: rtl ? right : left,
      endDrawer: rtl ? left : right,
      body: body,
    );
  }
}
