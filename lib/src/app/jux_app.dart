import 'package:jcore/jux.dart' show SessionContext;
import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';

import '../renderer/renderer.dart';
import '../renderer/renderer_registry.dart';
import '../workspace/workspace_host.dart';
import '../control/change_password.dart';
import '../control/domain_selector.dart';
import '../workspace/workspace.dart';
import '../workspace/workspace_layout_defaults.dart';
import '../workspace/workspace_layout_preferences.dart';

/// Renders the bootstrap controller and mounts the authorized window only
/// after catalog activation and authorized channel or domain selection.
class JuxApp extends StatefulWidget {
  const JuxApp({
    super.key,
    required this.appId,
    required this.title,
    required this.gateway,
    this.scope = WorkspaceScope.channel,
    this.editableServer = false,
    this.username = '',
    this.password = '',
    this.actions = const [],
    this.registry = const RendererRegistry.defaults(),
    this.loadLayoutDefaults,
    this.layoutPreferences,
    this.useScopedLayoutPreferences = false,
  });
  final String appId;
  final String title;
  final ApiGateway gateway;
  final WorkspaceScope scope;
  final bool editableServer;
  final String username;
  final String password;
  final List<WorkspaceAction> actions;
  final RendererRegistry registry;
  final WorkspaceLayoutDefaultsLoader? loadLayoutDefaults;

  /// Hosts opt into scoped storage and migration independently.
  final bool useScopedLayoutPreferences;

  /// Select a personal preferences document for the current user and workspace.
  final Map<String, Object?>? Function(int userId, String workspaceKey)?
  layoutPreferences;

  @override
  State<JuxApp> createState() => _JuxAppState();
}

class _JuxAppState extends State<JuxApp> {
  late JuxAppController _app = _create();
  Object? _preferenceSession;
  int? _preferenceUser;
  final _preferences = <String, WorkspaceLayoutPreferences>{};

  void _clearPreferences() {
    for (final controller in _preferences.values) {
      controller.dispose();
    }
    _preferences.clear();
    _preferenceSession = null;
    _preferenceUser = null;
  }

  WorkspaceLayoutPreferences _preferencesFor(JuxAppController app, String key) {
    // An authenticated ID of zero is valid. A missing ID has no disk scope.
    final id = app.client.userId;
    return _preferences.putIfAbsent(key, () {
      if (!widget.useScopedLayoutPreferences) {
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
    validateSchema: (schema) => widget.registry.validate(schema),
  );

  @override
  void didUpdateWidget(JuxApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.useScopedLayoutPreferences !=
        widget.useScopedLayoutPreferences) {
      _clearPreferences();
    }
    if (oldWidget.gateway != widget.gateway ||
        oldWidget.scope != widget.scope ||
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
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Password changed.')));
    }
  }

  @override
  Widget build(BuildContext context) => StateRenderer<JuxAppController>(
    router: _app.router,
    handle: _app.handle,
    builder: (context, app) =>
        widget.registry.render(RendererRole.app, null, _page(context, app)),
  );

  Widget _page(BuildContext context, JuxAppController app) {
    if (!identical(app.data, _preferenceSession) ||
        app.client.userId != _preferenceUser) {
      _clearPreferences();
      _preferenceSession = app.data;
      _preferenceUser = app.client.userId;
    }
    if (app.stage == JuxAppStage.selectingScope) {
      final domain = app.scope == WorkspaceScope.domain;
      return _ScopePage(
        key: ObjectKey(app.data),
        client: app.data!,
        domain: domain,
        onSelect: domain ? app.selectDomain : app.selectChannel,
        onSignOut: app.signOut,
      );
    }
    final window = app.window();
    if (window != null) {
      final workspace = window.workspace;
      final host = WorkspaceHost(
        session: SessionContext(
          userId: app.client.userId ?? 0,
          channelId: window.channelId,
        ),
        authorizedDestinationIds: workspace.workspace.destinations
            .map((d) => d.id)
            .toSet(),
        enabledGlobalActions: widget.actions,
        loadLayoutDefaults: widget.loadLayoutDefaults,
        preferenceController: _preferencesFor(app, workspace.workspace.key),
        layoutPreferences: widget.useScopedLayoutPreferences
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
      );
    }
    return _SignInPage(
      key: ObjectKey(app),
      stage: app.stage,
      server: widget.editableServer ? app.client.baseUri.toString() : null,
      error: app.error,
      title: widget.title,
      username: widget.username,
      password: widget.password,
      onSignIn: app.signIn,
      onRetry: app.retry,
      onReturnToSignIn: app.signOut,
    );
  }
}

class _ScopePage extends StatefulWidget {
  const _ScopePage({
    super.key,
    required this.client,
    required this.domain,
    required this.onSelect,
    required this.onSignOut,
  });

  final IDomainSource client;
  final bool domain;
  final ValueChanged<int> onSelect;
  final VoidCallback onSignOut;

  @override
  State<_ScopePage> createState() => _ScopePageState();
}

class _ScopePageState extends State<_ScopePage> {
  int? _selection;

  @override
  Widget build(BuildContext context) => Scaffold(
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
                widget.domain ? 'Select a domain' : 'Select a channel',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 24),
              DomainSelector(
                client: widget.client,
                value: _selection,
                label: widget.domain ? 'Domain' : 'Channel',
                mode: widget.domain
                    ? DomainSelectorMode.templateAndSolution
                    : DomainSelectorMode.framework,
                onChanged: (value) => setState(() => _selection = value),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _selection == null
                    ? null
                    : () => widget.onSelect(_selection!),
                child: const Text('Continue'),
              ),
              TextButton(
                onPressed: widget.onSignOut,
                child: const Text('Sign out'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SignInPage extends StatefulWidget {
  const _SignInPage({
    super.key,
    required this.stage,
    required this.server,
    required this.title,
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
    final failed = widget.stage == JuxAppStage.syncFailed;
    final label = switch (widget.stage) {
      JuxAppStage.ready => 'Sign in to MetaX',
      JuxAppStage.signingIn => 'Signing in…',
      JuxAppStage.selectingScope ||
      JuxAppStage.active ||
      JuxAppStage.syncing => 'Syncing data and UX schemas…',
      JuxAppStage.syncFailed => 'Retry schema sync',
      JuxAppStage.signingOut => 'Returning to sign in…',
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
                  const Icon(Icons.dataset, size: 64, color: Colors.blue),
                  const SizedBox(height: 16),
                  Text(
                    widget.title,
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  if (widget.server != null) ...[
                    TextField(
                      controller: _serverController,
                      enabled: ready,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Server URL',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextField(
                    controller: _usernameController,
                    autofillHints: const [AutofillHints.username],
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      border: OutlineInputBorder(),
                    ),
                    enabled: ready,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _passwordController,
                    autofillHints: const [AutofillHints.password],
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password',
                      border: OutlineInputBorder(),
                    ),
                    enabled: ready,
                    onSubmitted: ready ? (_) => _submit() : null,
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
                  FilledButton(onPressed: onPressed, child: Text(label)),
                  if (failed)
                    TextButton(
                      onPressed: widget.onReturnToSignIn,
                      child: const Text('Return to sign in'),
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
