import 'package:flutter/widgets.dart';
import 'package:jcore/jux.dart';

/// Immutable binding for the current target and text reference.
///
/// Passed down the widget tree via [UxBindingScope]. Available to default
/// children, replacements, and renderer overrides.
class UxBinding {
  const UxBinding({
    required this.target,
    this.dimensionSet,
    required this.textRef,
  });

  /// Current semantic target path.
  final UxTargetPath target;
  final String? dimensionSet;

  UxBinding child(List<String> path, UxTextReference reference) =>
      UxBinding(target: target.append(path), textRef: reference);

  /// Current text reference with ordered bases and fallback.
  final UxTextReference textRef;

  @override
  String toString() => 'UxBinding(target: $target, textRef: $textRef)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UxBinding &&
          other.target == target &&
          other.dimensionSet == dimensionSet &&
          other.textRef == textRef;

  @override
  int get hashCode => Object.hash(target, textRef, dimensionSet);
}

/// Inherited widget providing [UxBinding] down the widget tree.
///
/// Renderer overrides are invoked from a context **below** this binding,
/// so they can access it via [UxBindingScope.maybeOf].
class UxBindingScope extends InheritedWidget {
  const UxBindingScope({
    super.key,
    required this.binding,
    required super.child,
  });

  final UxBinding binding;

  /// Get the nearest binding, or null if none exists.
  static UxBinding? maybeOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<UxBindingScope>();
    return scope?.binding;
  }

  /// Get the nearest binding.
  ///
  /// Throws if no binding exists in the tree. Use [maybeOf] if the binding
  /// is optional.
  static UxBinding of(BuildContext context) {
    final binding = maybeOf(context);
    if (binding == null) {
      throw FlutterError(
        'UxBinding not found in context. '
        'Ensure UxBindingScope is above this widget.',
      );
    }
    return binding;
  }

  @override
  bool updateShouldNotify(UxBindingScope oldWidget) {
    return binding != oldWidget.binding;
  }
}
