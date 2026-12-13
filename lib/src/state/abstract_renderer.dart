/// Mixin for Flutter State classes that observe StateRouter changes.
///
/// AbstractRenderer provides the enroll/unroll lifecycle for connecting
/// Flutter widgets to JCore's StateRouter. Mix this into your State class
/// and implement onStateChange() to react to state updates.
///
/// ## Lifecycle
///
/// 1. **Enroll** - Subscribe to a StateHandle's changes
/// 2. **Receive** - Get initial state + subsequent changes
/// 3. **React** - Call setState() to rebuild with new state
/// 4. **Unroll** - Unsubscribe when widget disposes
///
/// ## Usage
///
/// ```dart
/// class MyPanel extends StatefulWidget {
///   final StateRouter router;
///   final StateHandle handle;
///
///   const MyPanel({
///     required this.router,
///     required this.handle,
///   });
///
///   @override
///   State<MyPanel> createState() => _MyPanelState();
/// }
///
/// class _MyPanelState extends State<MyPanel> with AbstractRenderer {
///   String _selectedId = '';
///   bool _hasChanges = false;
///
///   @override
///   void initState() {
///     super.initState();
///     enrollRenderer(widget.router, widget.handle);
///   }
///
///   @override
///   void dispose() {
///     unrollRenderer();
///     super.dispose();
///   }
///
///   @override
///   void onInitialState(Map<String, dynamic> state) {
///     // Load initial state without calling setState
///     _selectedId = state['selectedRecordId'] ?? '';
///     _hasChanges = state['hasChanges'] ?? false;
///   }
///
///   @override
///   void onStateChange(Map<String, dynamic> changes) {
///     setState(() {
///       if (changes.containsKey('selectedRecordId')) {
///         _selectedId = changes['selectedRecordId'];
///       }
///       if (changes.containsKey('hasChanges')) {
///         _hasChanges = changes['hasChanges'];
///       }
///     });
///   }
///
///   @override
///   Widget build(BuildContext context) {
///     return Text('Selected: $_selectedId, Changed: $_hasChanges');
///   }
/// }
/// ```
///
/// ## Key Points
///
/// - Call `enrollRenderer()` in `initState()`
/// - Call `unrollRenderer()` in `dispose()`
/// - Call `setState()` inside `onStateChange()` to trigger rebuilds
/// - Use `onInitialState()` to load state without triggering a rebuild
/// - Enrollment is single-use: unroll before re-enrolling
library;

import 'package:flutter/widgets.dart';
import 'package:jcore/jux.dart';

/// Mixin that connects Flutter State classes to StateRouter.
///
/// Provides enroll/unroll lifecycle and delivers state changes via
/// onStateChange() callback.
mixin AbstractRenderer {
  StateRouter? _router;
  StateHandle? _handle;
  int? _observerToken;

  /// Whether this renderer is currently enrolled.
  bool get isEnrolled => _observerToken != null;

  /// Current router (null if not enrolled).
  StateRouter? get router => _router;

  /// Current handle (null if not enrolled).
  StateHandle? get handle => _handle;

  /// Enroll to receive state changes from the given handle.
  ///
  /// Subscribes to the StateRouter and stores the observer token.
  /// Delivers initial state via onInitialState() synchronously.
  ///
  /// Throws StateError if already enrolled. Call unrollRenderer() first.
  void enrollRenderer(StateRouter router, StateHandle handle) {
    final initialState = bindRenderer<Map>(router, handle, (changes) {
      onStateChange(Map<String, dynamic>.from(changes));
    });
    if (initialState.isNotEmpty) {
      onInitialState(Map<String, dynamic>.from(initialState));
    }
  }

  /// Typed owners publish their current state directly. A renderer never
  /// reconstructs this state by merging partial widget-local copies.
  T bindRenderer<T>(StateRouter router, StateHandle handle, ValueChanged<T> onChange) {
    if (_observerToken != null) {
      throw StateError(
        'Already enrolled to ${_router.hashCode}:${_handle.toString()}. '
        'Call unrollRenderer() before enrolling again.',
      );
    }

    _router = router;
    _handle = handle;

    final (initialState, token) = router.enroll<T>(handle, onChange);
    _observerToken = token;
    return initialState;
  }

  /// Unroll from state changes (idempotent).
  ///
  /// Cancels the StateRouter subscription. Safe to call multiple times.
  /// Automatically called by disposeRenderer().
  void unrollRenderer() {
    final router = _router;
    final handle = _handle;
    final token = _observerToken;

    if (router != null && handle != null && token != null) {
      router.unroll(handle, token);
      _observerToken = null;
    }
  }

  /// Dispose renderer resources and unroll from state changes.
  ///
  /// Call this from your State's dispose() method:
  /// ```dart
  /// @override
  /// void dispose() {
  ///   disposeRenderer();
  ///   super.dispose();
  /// }
  /// ```
  void disposeRenderer() {
    unrollRenderer();
    _router = null;
    _handle = null;
  }

  /// Called once after enrollment with the initial state.
  ///
  /// Override to load initial state into local fields. This is called
  /// synchronously during enrollRenderer(), before the first build.
  ///
  /// Do NOT call setState() here - just assign to local fields.
  ///
  /// Default implementation does nothing.
  void onInitialState(Map<String, dynamic> state) {}

  /// Called when state changes.
  ///
  /// Must be implemented by the mixing class. Typically calls setState()
  /// to schedule a rebuild with the updated state.
  ///
  /// Changes is a sparse map containing only the fields that changed.
  ///
  /// Example:
  /// ```dart
  /// @override
  /// void onStateChange(Map<String, dynamic> changes) {
  ///   setState(() {
  ///     if (changes.containsKey('selectedId')) {
  ///       _selectedId = changes['selectedId'];
  ///     }
  ///     if (changes.containsKey('draft')) {
  ///       _draft = changes['draft'];
  ///     }
  ///   });
  /// }
  /// ```
  void onStateChange(Map<String, dynamic> changes) {}
}


/// Observes a retained JCore owner for the lifetime of one Flutter element.
class StateRenderer<T> extends StatefulWidget {
  const StateRenderer({super.key, required this.router, required this.handle, required this.builder});

  final StateRouter router;
  final StateHandle handle;
  final Widget Function(BuildContext context, T state) builder;

  @override
  State<StateRenderer<T>> createState() => _StateRendererState<T>();
}

class _StateRendererState<T> extends State<StateRenderer<T>> with AbstractRenderer {
  late T _state;

  void _bind() {
    final scope = widget.router;
    final target = widget.handle;
    _state = bindRenderer<T>(scope, target, (value) {
      if (mounted && scope == router && handle == target && isEnrolled) {
        setState(() => _state = value);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _bind();
  }

  @override
  void didUpdateWidget(StateRenderer<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.router != widget.router || oldWidget.handle != widget.handle) {
      unrollRenderer();
      _bind();
    }
  }

  @override
  void dispose() {
    disposeRenderer();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _state);
}
