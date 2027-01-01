import '../localization/ux_binding.dart';
import '../localization/jux_localization_scope.dart';
import '../localization/message_resolver.dart';

import 'package:jcore/jux.dart' show UxTextReference, UxTargetPath;
import 'package:jcore/jux.dart'
    show PanelActionBarConfig, SessionContext, DimensionSet;
import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';

import '../renderer/renderer.dart';
import '../renderer/renderer_registry.dart';
import '../workspace/workspace_host.dart';
import '../workspace/panel_workspace_view.dart';
import '../control/change_password.dart';
import '../control/domain_selector.dart';
import '../workspace/workspace.dart';
import '../workspace/workspace_layout_defaults.dart';
import '../workspace/workspace_layout_preferences.dart';
import '../workspace/workspace_configuration_page.dart';

/// Renders the bootstrap controller and mounts the authorized window only
/// after catalog activation and authorized channel or domain selection.
class JuxApp extends StatefulWidget {
  const JuxApp({
    super.key,
    required this.appId,
    required this.title,
    required this.gateway,
    this.signInLogo = const Icon(Icons.dataset, size: 64, color: Colors.blue),
    this.scope = WorkspaceScope.channel,
    this.panelLoader,
    this.physicalKeyboard,
    this.actionOptions,
    this.notificationsBuilder,
    this.panelApplicationActions,
    this.panelWindowBuilder,
    this.editableServer = false,
    this.username = '',
    this.password = '',
    this.actions = const [],
    this.registry = const RendererRegistry.defaults(),
    this.loadLayoutDefaults,
    this.layoutPreferences,
    this.useScopedLayoutPreferences = false,
    this.configureWorkspaceOnEntry = false,
  });
  final String appId;
  final String title;
  final ApiGateway gateway;

  /// Centered above the app title on the sign-in screen.
  final Widget signInLogo;

  final WorkspaceScope scope;
  final DomainPanelLoader? panelLoader;
  final Stream<bool>? physicalKeyboard;
  final PanelActionBarConfig? Function(String placement)? actionOptions;

  /// Optional content for Notifications in the scrollable right drawer.
  final WidgetBuilder? notificationsBuilder;

  /// Host actions for the Application section of a signed-in panel window.
  final Widget? Function(JuxAppController, DomainPanelSession, bool?)?
  panelApplicationActions;

  /// Allows a host to compose the authorized panel window or return it as-is.
  final Widget Function(PanelWorkspaceView window)? panelWindowBuilder;
  final bool editableServer;
  final String username;
  final String password;
  final List<WorkspaceAction> actions;
  final RendererRegistry registry;
  final WorkspaceLayoutDefaultsLoader? loadLayoutDefaults;

  /// Hosts opt into scoped storage and migration independently.
  final bool useScopedLayoutPreferences;

  /// Shows the full configuration page after channel selection. The page
  /// requires all 18 settings, so opting in also enables scoped preferences.
  final bool configureWorkspaceOnEntry;

  /// Select a personal preferences document for the current user and workspace.
  final Map<String, Object?>? Function(int userId, String workspaceKey)?
  layoutPreferences;

  bool get _scoped => useScopedLayoutPreferences || configureWorkspaceOnEntry;

  @override
  State<JuxApp> createState() => _JuxAppState();
}

class _JuxAppState extends State<JuxApp> {
  late JuxAppController _app = _create();
  Object? _preferenceSession;
  String? _expanded;
  String? _panelError;
  int _windowSerial = 1;
  int? _preferenceUser;
  final _preferences = <String, WorkspaceLayoutPreferences>{};

  void _clearPreferences() {
    for (final controller in _preferences.values) {
      controller.dispose();
    }
    _preferences.clear();
    _preferenceSession = null;
    _expanded = null;
    _panelError = null;
    _windowSerial = 1;
    _preferenceUser = null;
  }

  WorkspaceLayoutPreferences _preferencesFor(JuxAppController app, String key) {
    // An authenticated ID of zero is valid. A missing ID has no disk scope.
    final id = app.client.userId;
    return _preferences.putIfAbsent(key, () {
      if (!widget._scoped) {
        return WorkspaceLayoutPreferences.legacy();
      }
      return WorkspaceLayoutPreferences(
        scope: id == null
            ? null
            : (appKey: app.appId, userKey: 'u_$id', workspaceKey: key),
        initial: id == null ? null : widget.layoutPreferences?.call(id, key),
      );
    });
  }

  JuxAppController _create() => JuxAppController(
    appId: widget.appId,
    client: widget.gateway,
    scope: widget.scope,
    panelLoader: widget.panelLoader,
    validateSchema: (schema) => widget.registry.validate(schema),
  );

  @override
  void didUpdateWidget(JuxApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget._scoped != widget._scoped) {
      _clearPreferences();
    }
    if (oldWidget.gateway != widget.gateway ||
        oldWidget.scope != widget.scope ||
        oldWidget.panelLoader != widget.panelLoader ||
        oldWidget.appId != widget.appId) {
      _clearPreferences();
      _app.dispose();
      _app = _create();
    }
  }

  @override
  void dispose() {
    _clearPreferences();
    _app.dispose();
    super.dispose();
  }

  Future<void> _changePassword(JuxWindow window) async {
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ChangePasswordDialog(onSubmit: window.changePassword),
    );
    if (mounted && window == _app.window() && changed == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            resolveSharedMessage(
              context,
              'password.changed',
              fallback: 'Password changed.',
            ),
          ),
        ),
      );
    }
  }

  UxBinding get _binding => UxBinding(
    target: UxTargetPath.build([
      JuxLocalizationScope.maybeOf(context)?.appKey ?? widget.appId,
    ]),
    textRef: UxTextReference.derived(null, widget.title, [
      ['app', widget.appId],
    ]),
  );
  @override
  Widget build(BuildContext context) => StateRenderer<JuxAppController>(
    router: _app.router,
    handle: _app.handle,
    builder: (context, app) => widget.registry.render(
      RendererRole.app,
      null,
      _page(context, app),
      binding: _binding,
    ),
  );

  /// Named Panel windows share the authenticated scope and have independent
  /// focus trees. Tile them when space permits, retaining the others on resize.
  Widget _panelWindows(
    BuildContext context,
    JuxAppController app,
    bool? keyboard,
  ) {
    final windows = app.panelWindows;
    final message = app.stage == JuxAppStage.active ? app.error : null;
    final changed = message != _panelError;
    _panelError = message;
    if (changed && message != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _app == app && app.error == message) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(message)));
        }
      });
    }
    return LayoutBuilder(
      builder: (context, bounds) {
        final canTile = bounds.maxWidth >= windows.length * 420;
        final expanded = windows.containsKey(_expanded)
            ? _expanded
            : canTile
            ? null
            : windows.keys.first;
        final width = expanded == null
            ? bounds.maxWidth / windows.length
            : bounds.maxWidth;
        Widget action(IconData icon, String title, VoidCallback run) => Builder(
          builder: (drawer) => ListTile(
            leading: Icon(icon),
            title: Text(title),
            onTap: () {
              Scaffold.of(drawer).closeEndDrawer();
              Scaffold.of(drawer).closeDrawer();
              run();
            },
          ),
        );
        Widget panel(String name, DomainPanelSession session) {
          final key = session.document.workspace.key;
          final preferences = name == 'main'
              ? _preferencesFor(app, key)
              : _preferences.putIfAbsent(
                  'window:$name:$key',
                  () => WorkspaceLayoutPreferences(scope: null),
                );
          final window = PanelWorkspaceView(
            key: ObjectKey(session),
            app: app,
            session: session,
            windowName: name,
            controlsExit: name == (expanded ?? windows.keys.first),
            preferences: preferences,
            physicalKeyboard: keyboard,
            tiled: expanded == null && windows.length > 1,
            actionOptions: widget.actionOptions,
            applicationTitle: widget.title,
            applicationActions: widget.panelApplicationActions?.call(
              app,
              session,
              keyboard,
            ),
            notificationsBuilder: widget.notificationsBuilder,
            windowActions: [
              action(Icons.add_box_outlined, 'New window', () async {
                final next = 'window-${++_windowSerial}';
                final ok = await app.setWindow(next, session.domain);
                if (!mounted || !context.mounted || app != _app) return;
                if (ok) {
                  setState(
                    () => _expanded =
                        bounds.maxWidth >= (windows.length + 1) * 420
                        ? null
                        : next,
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Could not open a workspace window.'),
                    ),
                  );
                }
              }),
              if (windows.length > 1) ...[
                if (expanded == null)
                  action(
                    Icons.fit_screen,
                    'Show only this window',
                    () => setState(() => _expanded = name),
                  )
                else ...[
                  if (canTile)
                    action(
                      Icons.view_week_outlined,
                      'Tile windows',
                      () => setState(() => _expanded = null),
                    ),
                  for (final (i, other) in windows.keys.indexed)
                    if (other != name)
                      action(
                        Icons.window_outlined,
                        'Window ${i + 1} · ${app.domainName(windows[other]!.domain)}',
                        () => setState(() => _expanded = other),
                      ),
                ],
                action(Icons.close, 'Close window', () async {
                  if (await app.setWindow(
                        name,
                        null,
                        confirmDiscard: () => confirmDiscard(context),
                      ) &&
                      mounted) {
                    if (name != 'main') {
                      _preferences.remove('window:$name:$key')?.dispose();
                    }
                    setState(() => _expanded = null);
                  }
                }),
              ],
            ],
          );
          return widget.panelWindowBuilder?.call(window) ?? window;
        }

        return Stack(
          children: [
            for (final (i, name) in windows.keys.indexed)
              Positioned(
                key: ValueKey('workspace-window-$name'),
                left: expanded == null ? i * width : 0,
                top: 0,
                bottom: 0,
                width: width,
                child: Offstage(
                  offstage: expanded != null && expanded != name,
                  child: FocusScope(
                    canRequestFocus: expanded == null || expanded == name,
                    child: panel(name, windows[name]!),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _page(BuildContext context, JuxAppController app) {
    if (!identical(app.data, _preferenceSession) ||
        app.client.userId != _preferenceUser) {
      _clearPreferences();
      _preferenceSession = app.data;
      _preferenceUser = app.client.userId;
    }
    final selecting = app.stage == JuxAppStage.selectingScope;
    Widget picker() {
      final domain = app.scope == WorkspaceScope.domain;
      return _ScopePage(
        key: ObjectKey(app.data),
        client: app.data!,
        domain: domain,
        onSelect: domain ? app.selectDomain : app.selectChannel,
        onSignOut: () => app.signOut(
          confirmDiscard: () => confirmDiscard(context, signingOut: true),
        ),
        onCancel: app.switchingDomain ? app.cancelDomainChange : null,
      );
    }

    if (app.panelWindows.isNotEmpty) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Offstage(
            offstage: selecting,
            child: ExcludeFocus(
              excluding: selecting,
              child: StreamBuilder<bool>(
                stream: widget.physicalKeyboard,
                builder: (context, snapshot) => _panelWindows(
                  context,
                  app,
                  snapshot.connectionState == ConnectionState.waiting
                      ? null
                      : snapshot.data == true && !snapshot.hasError,
                ),
              ),
            ),
          ),
          if (selecting) picker(),
        ],
      );
    }
    if (selecting) return picker();
    final window = app.window();
    if (window != null) {
      final workspace = window.workspace;
      final preferences = _preferencesFor(app, workspace.workspace.key);
      Widget render(
        WorkspaceLayoutDefaultsLoader? load,
        Future<void> Function()? settings,
        Map<String, DimensionSet> dimensionSets,
      ) {
        final host = WorkspaceHost(
          actionOptions: widget.actionOptions,
          applicationTitle: widget.title,
          notificationsBuilder: widget.notificationsBuilder,
          session: SessionContext(
            userId: app.client.userId ?? 0,
            channelId: window.channelId,
          ),
          authorizedDestinationIds: workspace.workspace.destinations
              .map((d) => d.id)
              .toSet(),
          enabledGlobalActions: widget.actions,
          loadLayoutDefaults: load,
          onWorkspaceSettings: settings,
          preferenceController: preferences,
          layoutPreferences: widget._scoped
              ? null
              : widget.layoutPreferences?.call(
                  app.client.userId ?? 0,
                  workspace.workspace.key,
                ),
          onChangeDomain: window.domain == null
              ? null
              : () => app.setWindow(
                  'main',
                  null,
                  confirmDiscard: () => confirmDiscard(context),
                ),
          onRequestSignOut: (_) => app.signOut(
            confirmDiscard: () => confirmDiscard(context, signingOut: true),
          ),
          onRequestChangePassword: () => _changePassword(window),
          dimensionSets: dimensionSets,
        );
        return widget.registry.render(
          RendererRole.workspace,
          workspace.workspace.uix.i,
          Workspace(
            key: ObjectKey(window),
            controller: workspace,
            client: window,
            host: host,
            registry: widget.registry,
          ),
          binding: _binding.child([
            workspace.workspace.key,
          ], workspace.workspace.textReference()),
        );
      }

      if (!widget.configureWorkspaceOnEntry) {
        return render(widget.loadLayoutDefaults, null, workspace.dimensionSets);
      }
      return _WorkspaceEntry(
        key: ValueKey((window, preferences)),
        app: app,
        window: window,
        preferences: preferences,
        loadDefaults: widget.loadLayoutDefaults,
        dimensionSets: workspace.dimensionSets,
        workspaceBuilder: render,
      );
    }
    return _SignInPage(
      key: ObjectKey(app),
      stage: app.stage,
      server: widget.editableServer ? app.client.baseUri.toString() : null,
      error: app.error,
      title: resolveName(context, _binding.textRef),
      logo: widget.signInLogo,
      username: widget.username,
      password: widget.password,
      onSignIn: app.signIn,
      onRetry: app.retry,
      onReturnToSignIn: app.signOut,
    );
  }
}

/// One authorized window owns both the initial choice and later settings
/// routes. Display changes can rerun resolution without starting a new load.
class _WorkspaceEntry extends StatefulWidget {
  const _WorkspaceEntry({
    super.key,
    required this.app,
    required this.window,
    required this.preferences,
    required this.loadDefaults,
    required this.dimensionSets,
    required this.workspaceBuilder,
  });

  final JuxAppController app;
  final JuxWindow window;
  final WorkspaceLayoutPreferences preferences;
  final WorkspaceLayoutDefaultsLoader? loadDefaults;
  final Map<String, DimensionSet> dimensionSets;
  final Widget Function(
    WorkspaceLayoutDefaultsLoader?,
    Future<void> Function()?,
    Map<String, DimensionSet>,
  )
  workspaceBuilder;

  @override
  State<_WorkspaceEntry> createState() => _WorkspaceEntryState();
}

class _WorkspaceEntryState extends State<_WorkspaceEntry> {
  late final Future<String> _ready = _prepare();
  late final Future<WorkspaceLayoutDefaults> _defaults = _loadDefaults();
  MaterialPageRoute<void>? _settings;
  bool _entered = false;

  Future<WorkspaceLayoutDefaults> _loadDefaults() async {
    try {
      return await widget.loadDefaults?.call() ??
          const WorkspaceLayoutDefaults();
    } catch (_) {
      return const WorkspaceLayoutDefaults();
    }
  }

  Future<String> _prepare() async {
    // The channel selector has already populated this session's catalog.
    final id = widget.window.channelId;
    final session = widget.app.data!;
    await widget.preferences.ready;
    if (mounted) {
      try {
        final domains = await session.getDomains();
        for (final domain in domains) {
          if (domain.id == id) return domain.name;
        }
      } catch (_) {
        // A missing label cannot invalidate an already authorized channel.
      }
    }
    return 'Channel $id';
  }

  Future<WorkspaceLayoutDefaults> _sharedDefaults() => _defaults;

  Widget _form(String channel, {VoidCallback? close}) {
    final definition = widget.window.workspace.workspace;
    return FutureBuilder<WorkspaceLayoutDefaults>(
      future: _defaults,
      builder: (context, snapshot) => WorkspaceConfigurationPage(
        title: resolveName(context, definition.textReference()),
        channel: channel,
        bar: definition.bar,
        defaults: snapshot.data ?? const WorkspaceLayoutDefaults(),
        preferences: widget.preferences,
        onConfirm: close ?? () => setState(() => _entered = true),
        onCancel: close ?? () => widget.app.setWindow('main', null),
        onSignOut: close == null ? widget.app.signOut : null,
      ),
    );
  }

  Future<void> _openSettings(String channel) async {
    if (!mounted || _settings != null) return;
    final navigator = Navigator.of(context);
    final route = MaterialPageRoute<void>(
      builder: (context) => mounted
          ? _form(channel, close: () => navigator.pop())
          : const SizedBox.shrink(),
    );
    _settings = route;
    await navigator.push(route);
    await route.completed;
    _settings = null;
  }

  @override
  void dispose() {
    // A host can replace its gateway/session while a route is still open.
    final route = _settings;
    if (route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: _ready,
    builder: (context, snapshot) {
      final channel = snapshot.data;
      if (channel == null) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (!_entered) return _form(channel);
      return widget.workspaceBuilder(
        _sharedDefaults,
        () => _openSettings(channel),
        widget.dimensionSets,
      );
    },
  );
}

class _ScopePage extends StatefulWidget {
  const _ScopePage({
    super.key,
    required this.client,
    required this.domain,
    required this.onSelect,
    required this.onSignOut,
    this.onCancel,
  });

  final IDomainSource client;
  final bool domain;
  final ValueChanged<int> onSelect;
  final VoidCallback? onCancel;
  final VoidCallback onSignOut;

  @override
  State<_ScopePage> createState() => _ScopePageState();
}

class _ScopePageState extends State<_ScopePage> {
  int? _frameworkDomainId;
  int? _workingDomainId;

  @override
  Widget build(BuildContext context) {
    final root = UxBindingScope.of(context);
    // For domain scope, show combined framework + working domain selection
    if (widget.domain) {
      return Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    resolveSharedMessage(
                      context,
                      'scope.domains',
                      fallback: 'Select domains',
                    ),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 24),
                  UxBindingScope(
                    binding: root.child([
                      'scope',
                      'framework',
                    ], UxTextReference.single('scope.framework', 'framework')),
                    child: DomainSelector(
                      client: widget.client,
                      value: _frameworkDomainId,
                      label: resolveSharedMessage(
                        context,
                        'scope.framework',
                        fallback: 'Framework Domain',
                      ),
                      mode: DomainSelectorMode.framework,
                      onChanged: (value) => setState(() {
                        _frameworkDomainId = value;
                        // Reset working domain when framework changes
                        _workingDomainId = null;
                      }),
                    ),
                  ),
                  const SizedBox(height: 20),
                  UxBindingScope(
                    binding: root.child([
                      'scope',
                      'working',
                    ], UxTextReference.single('scope.working', 'working')),
                    child: DomainSelector(
                      key: ValueKey(_frameworkDomainId),
                      client: widget.client,
                      value: _workingDomainId,
                      label: resolveSharedMessage(
                        context,
                        'scope.working',
                        fallback: 'Working Domain',
                      ),
                      mode: DomainSelectorMode.templateAndSolution,
                      channelId: _frameworkDomainId,
                      onChanged: (value) =>
                          setState(() => _workingDomainId = value),
                    ),
                  ),
                  const SizedBox(height: 24),
                  UxNativeControl(
                    target: root.target.append(['scope', 'continue']),
                    child: FilledButton(
                      onPressed:
                          _frameworkDomainId == null || _workingDomainId == null
                          ? null
                          : () => widget.onSelect(_workingDomainId!),
                      child: Text(
                        resolveSharedMessage(
                          context,
                          'scope.continue',
                          fallback: 'Continue',
                        ),
                      ),
                    ),
                  ),
                  if (widget.onCancel != null)
                    TextButton(
                      onPressed: widget.onCancel,
                      child: const Text('Cancel'),
                    ),
                  UxNativeControl(
                    target: root.target.append(['scope', 'signOut']),
                    child: TextButton(
                      onPressed: widget.onSignOut,
                      child: Text(
                        resolveSharedMessage(
                          context,
                          'workspace.signOut',
                          fallback: 'Sign out',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // For channel scope, show single channel selector (unchanged)
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  resolveSharedMessage(
                    context,
                    'scope.channelTitle',
                    fallback: 'Select a channel',
                  ),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 24),
                UxBindingScope(
                  binding: root.child([
                    'scope',
                    'channel',
                  ], UxTextReference.single('scope.channel', 'channel')),
                  child: DomainSelector(
                    client: widget.client,
                    value: _workingDomainId,
                    label: resolveSharedMessage(
                      context,
                      'scope.channel',
                      fallback: 'Channel',
                    ),
                    mode: DomainSelectorMode.framework,
                    onChanged: (value) =>
                        setState(() => _workingDomainId = value),
                  ),
                ),
                const SizedBox(height: 24),
                UxNativeControl(
                  target: root.target.append(['scope', 'continue']),
                  child: FilledButton(
                    onPressed: _workingDomainId == null
                        ? null
                        : () => widget.onSelect(_workingDomainId!),
                    child: Text(
                      resolveSharedMessage(
                        context,
                        'scope.continue',
                        fallback: 'Continue',
                      ),
                    ),
                  ),
                ),
                UxNativeControl(
                  target: root.target.append(['scope', 'signOut']),
                  child: TextButton(
                    onPressed: widget.onSignOut,
                    child: Text(
                      resolveSharedMessage(
                        context,
                        'workspace.signOut',
                        fallback: 'Sign out',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SignInPage extends StatefulWidget {
  const _SignInPage({
    super.key,
    required this.stage,
    required this.server,
    required this.title,
    required this.logo,
    required this.username,
    required this.password,
    required this.error,
    required this.onSignIn,
    required this.onRetry,
    required this.onReturnToSignIn,
  });

  final JuxAppStage stage;
  final String? server;
  final String title;
  final Widget logo;
  final String username;
  final String password;
  final String? error;
  final void Function(String, String, {String? endpoint}) onSignIn;
  final VoidCallback onRetry;
  final VoidCallback onReturnToSignIn;

  @override
  State<_SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<_SignInPage> {
  late final _serverController = TextEditingController(text: widget.server);
  late final _usernameController = TextEditingController(text: widget.username);
  late final _passwordController = TextEditingController(text: widget.password);

  @override
  void dispose() {
    _serverController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    widget.onSignIn(
      _usernameController.text,
      _passwordController.text,
      endpoint: widget.server == null ? null : _serverController.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready = widget.stage == JuxAppStage.ready;
    final root = UxBindingScope.of(context).target;
    final failed = widget.stage == JuxAppStage.syncFailed;
    final serverLabel = resolveSharedMessage(
      context,
      'auth.server',
      fallback: 'Server URL',
    );
    final usernameLabel = resolveSharedMessage(
      context,
      'auth.username',
      fallback: 'Username',
    );
    final passwordLabel = resolveSharedMessage(
      context,
      'auth.password',
      fallback: 'Password',
    );
    final label = switch (widget.stage) {
      JuxAppStage.ready => resolveSharedMessage(
        context,
        'auth.signIn',
        fallback: 'Sign in to MetaX',
      ),
      JuxAppStage.signingIn => resolveSharedMessage(
        context,
        'auth.signingIn',
        fallback: 'Signing in…',
      ),
      JuxAppStage.selectingScope ||
      JuxAppStage.active ||
      JuxAppStage.syncing => resolveSharedMessage(
        context,
        'auth.syncing',
        fallback: 'Syncing data and UX schemas…',
      ),
      JuxAppStage.syncFailed => resolveSharedMessage(
        context,
        'auth.retry',
        fallback: 'Retry schema sync',
      ),
      JuxAppStage.signingOut => resolveSharedMessage(
        context,
        'auth.signingOut',
        fallback: 'Returning to sign in…',
      ),
    };
    final onPressed = switch (widget.stage) {
      JuxAppStage.ready => _submit,
      JuxAppStage.syncFailed => widget.onRetry,
      _ => null,
    };

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(child: widget.logo),
                  const SizedBox(height: 16),
                  Text(
                    widget.title,
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  if (widget.server != null) ...[
                    UxNativeControl(
                      target: root.append(['auth', 'server']),
                      child: MergeSemantics(
                        child: TextField(
                          controller: _serverController,
                          enabled: ready,
                          keyboardType: TextInputType.url,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: serverLabel,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  UxNativeControl(
                    target: root.append(['auth', 'username']),
                    child: MergeSemantics(
                      child: TextField(
                        controller: _usernameController,
                        autofillHints: const [AutofillHints.username],
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: usernameLabel,
                          border: const OutlineInputBorder(),
                        ),
                        enabled: ready,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  UxNativeControl(
                    target: root.append(['auth', 'password']),
                    child: MergeSemantics(
                      child: TextField(
                        controller: _passwordController,
                        autofillHints: const [AutofillHints.password],
                        obscureText: true,
                        decoration: InputDecoration(
                          labelText: passwordLabel,
                          border: const OutlineInputBorder(),
                        ),
                        enabled: ready,
                        onSubmitted: ready ? (_) => _submit() : null,
                      ),
                    ),
                  ),
                  if (widget.error case final error?)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        error,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),
                  UxNativeControl(
                    target: root.append(['auth', 'submit']),
                    child: FilledButton(
                      onPressed: onPressed,
                      child: Text(label),
                    ),
                  ),
                  if (failed)
                    TextButton(
                      onPressed: widget.onReturnToSignIn,
                      child: Text(
                        resolveSharedMessage(
                          context,
                          'auth.return',
                          fallback: 'Return to sign in',
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
