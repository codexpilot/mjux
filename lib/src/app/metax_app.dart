import 'package:jcore/jux.dart' show SessionContext;
import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';

import '../renderer/abstract_renderer.dart';
import '../renderer/renderer_registry.dart';
import '../workspace/workspace_host.dart';
import '../control/change_password.dart';
import '../control/domain_selector.dart';
import '../workspace/record_workspace.dart';

/// Renders the bootstrap controller and mounts the authorized window only
/// after both catalog activation and channel selection.
class MetaXApp extends StatefulWidget {
  const MetaXApp({
    super.key,
    required this.appId,
    required this.title,
    required this.gateway,
    this.username = '',
    this.password = '',
    this.actions = const [],
    this.registry = const RendererRegistry.defaults(),
  });
  final String appId;
  final String title;
  final MetaXGateway gateway;
  final String username;
  final String password;
  final List<WorkspaceAction> actions;
  final RendererRegistry registry;

  @override
  State<MetaXApp> createState() => _MetaXAppState();
}

class _MetaXAppState extends State<MetaXApp> {
  late MetaXAppController _app = _create();

  MetaXAppController _create() => MetaXAppController(
    appId: widget.appId,
    client: widget.gateway,
    validateSchema: (schema) => widget.registry.validate(schema),
  );

  @override
  void didUpdateWidget(MetaXApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.gateway != widget.gateway ||
        oldWidget.appId != widget.appId) {
      _app.dispose();
      _app = _create();
    }
  }

  @override
  void dispose() {
    _app.dispose();
    super.dispose();
  }

  Future<void> _changePassword(MetaXWindow window) async {
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ChangePasswordDialog(client: window),
    );
    if (mounted && window == _app.window() && changed == true) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Password changed.')));
    }
  }

  @override
  Widget build(BuildContext context) => StateRenderer<MetaXAppController>(
    router: _app.router,
    handle: _app.handle,
    builder: (context, app) =>
        widget.registry.render(RendererRole.app, null, _page(context, app)),
  );

  Widget _page(BuildContext context, MetaXAppController app) {
    if (app.stage == MetaXStage.selectingChannel) {
      return _ChannelPage(
        key: ObjectKey(app.data),
        client: app.data!,
        onSelect: app.selectChannel,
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
        onRequestSignOut: (_) => app.signOut(
          confirmDiscard: () => confirmDiscard(context, signingOut: true),
        ),
        onRequestChangePassword: () => _changePassword(window),
      );
      return widget.registry.render(
        RendererRole.workspace,
        workspace.workspace.uix.i,
        MetaXWorkspace(
          key: ObjectKey(window),
          controller: workspace,
          client: window,
          host: host,
          registry: widget.registry,
        ),
      );
    }
    return _SignInPage(
      stage: app.stage,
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

class _ChannelPage extends StatefulWidget {
  const _ChannelPage({
    super.key,
    required this.client,
    required this.onSelect,
    required this.onSignOut,
  });

  final MetaXDomainSource client;
  final ValueChanged<int> onSelect;
  final VoidCallback onSignOut;

  @override
  State<_ChannelPage> createState() => _ChannelPageState();
}

class _ChannelPageState extends State<_ChannelPage> {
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
                'Select a channel',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 24),
              DomainSelector(
                client: widget.client,
                value: _selection,
                label: 'Channel',
                mode: DomainSelectorMode.framework,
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
    required this.stage,
    required this.title,
    required this.username,
    required this.password,
    required this.error,
    required this.onSignIn,
    required this.onRetry,
    required this.onReturnToSignIn,
  });

  final MetaXStage stage;
  final String title;
  final String username;
  final String password;
  final String? error;
  final void Function(String, String) onSignIn;
  final VoidCallback onRetry;
  final VoidCallback onReturnToSignIn;

  @override
  State<_SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<_SignInPage> {
  late final _usernameController = TextEditingController(text: widget.username);
  late final _passwordController = TextEditingController(text: widget.password);

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    widget.onSignIn(_usernameController.text, _passwordController.text);
  }

  @override
  Widget build(BuildContext context) {
    final ready = widget.stage == MetaXStage.ready;
    final failed = widget.stage == MetaXStage.syncFailed;
    final label = switch (widget.stage) {
      MetaXStage.ready => 'Sign in to MetaX',
      MetaXStage.signingIn => 'Signing in…',
      MetaXStage.selectingChannel ||
      MetaXStage.active ||
      MetaXStage.syncing => 'Syncing data and UX schemas…',
      MetaXStage.syncFailed => 'Retry schema sync',
      MetaXStage.signingOut => 'Returning to sign in…',
    };
    final onPressed = switch (widget.stage) {
      MetaXStage.ready => _submit,
      MetaXStage.syncFailed => widget.onRetry,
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
